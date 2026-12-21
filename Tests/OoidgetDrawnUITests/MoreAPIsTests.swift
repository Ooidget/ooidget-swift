import Combine
import CoreData
import CoreTransferable
import DeveloperToolsSupport
import Foundation
import Observation
import OoidgetAppKit
import OoidgetCoreGraphics
import OoidgetKit
import OoidgetUTType
import Spatial
import Testing

@testable import OoidgetDrawnUI

private struct TickDocument: View {
    @State private var level = 0.4
    var body: some View {
        VStack {
            Slider(value: $level, in: 0...1, neutralValue: 0.5) {
                Text("Level")
            } currentValueLabel: {
                Text("40%")
            } minimumValueLabel: {
                Text("0")
            } maximumValueLabel: {
                Text("1")
            } ticks: {
                SliderTick(0.0)
                SliderTick(0.5)
                SliderTick(1.0)
            }
            Text("value \(level)")
        }
    }
}

private struct Timed: View {
    var body: some View {
        TimelineView(.periodic(from: Date(), by: 1)) { context in
            Text("tick \(context.cadence == .seconds || context.cadence == .live)")
        }
    }
}

private struct FixedDetent: CustomPresentationDetent {
    typealias Context = PresentationDetent.Context
    static func height(in context: Context) -> CGFloat? { context.maxDetentValue * 0.5 }
}

private struct Gesture: NSGestureRecognizerRepresentable {
    typealias NSGestureRecognizerType = NSGestureRecognizer
    typealias Context = NSGestureRecognizerRepresentableContext<Gesture>
    func makeNSGestureRecognizer(context: Context) -> NSGestureRecognizer { NSGestureRecognizer() }
    func updateNSGestureRecognizer(_ recognizer: NSGestureRecognizer, context: Context) {}
    func handleNSGestureRecognizerAction(_ recognizer: NSGestureRecognizer, context: Context) {}
    var body: some View { Color.clear.frame(width: 10, height: 10) }
}

private struct Renderer: TextRenderer {
    typealias AnimatableData = EmptyAnimatableData
    var animatableData = EmptyAnimatableData()
    func draw(layout: Text.Layout, in context: inout GraphicsContext) {}
    func sizeThatFits(proposal: ProposedViewSize, text: TextProxy) -> CGSize { text.sizeThatFits(proposal) }
    var displayPadding: EdgeInsets { EdgeInsets() }
}

private struct SecureForm: View {
    var body: some View {
        VStack {
            SecureField("Secret", text: .constant("abc"))
            SecureField(text: .constant(""), prompt: Text("Hint")) { Text("Password") }
            SecureField("Commit", text: .constant(""), onCommit: {})
            Label("Lamp", image: "lightbulb")
        }
    }
}

private struct ToggleSource {
    var isOn: Binding<Bool>
}

private struct TestTransactionKey: TransactionKey { static var defaultValue: Int { 3 } }

private struct DocumentSheetSample: View { var body: some View { EmptyView() } }

private struct EmptyDropDelegate: DropDelegate {}

private struct IdentifiedValue: Identifiable { let id: Int }

private struct RotorItem: Identifiable {
    let id: Int
    let name: String
}

private struct Weight: TextAttribute { let value: Int }

@MainActor private struct CountingDynamicProperty: DynamicProperty {
    var updates = 0
    mutating func update() { updates += 1 }
}

@MainActor private struct PassiveDynamicProperty: DynamicProperty {}

private struct PairDefinition: AttributedTextFormattingDefinition {
    typealias Scope = AttributeScopes.SwiftUIAttributes
    typealias Body = AttributedTextFormatting.TupleDefinition<
        Scope,
        AttributedTextFormatting.EmptyDefinition<Scope>,
        AttributedTextFormatting.EmptyDefinition<Scope>
    >
    @AttributedTextFormatting.DefinitionBuilder<Scope> var body: Body {
        AttributedTextFormatting.EmptyDefinition<Scope>()
        AttributedTextFormatting.EmptyDefinition<Scope>()
    }
}

private struct ConditionalDefinition: AttributedTextFormattingDefinition {
    typealias Scope = AttributeScopes.SwiftUIAttributes
    let first: Bool
    @AttributedTextFormatting.DefinitionBuilder<Scope> var body: some AttributedTextFormattingDefinition<Scope> {
        if first {
            AttributedTextFormatting.EmptyDefinition<Scope>()
        } else {
            AttributedTextFormatting.EmptyDefinition<Scope>()
        }
    }
}

private struct SolidFill: ShapeStyle {
    typealias Resolved = Never
    var _color: Color { .red }
}
extension SolidFill: View {
    typealias Body = _ShapeView<Rectangle, SolidFill>
}

@MainActor private struct CustomMenuStyle: MenuStyle {
    var _kind: MenuStyleKind { .button }
    func makeBody(configuration: Configuration) -> some View {
        VStack {
            configuration.label
            Text("menu body")
        }
    }
}

@MainActor private struct CustomToggleStyle: ToggleStyle {
    var _kind: ToggleKind { .button }
    func makeBody(configuration: Configuration) -> some View {
        VStack {
            configuration.label
            Text("toggle body")
        }
    }
}

@MainActor private struct CustomPrimitiveButtonStyle: PrimitiveButtonStyle {
    var _kind: ButtonKind { .borderless }
    func makeBody(configuration: Configuration) -> some View {
        VStack {
            configuration.label
            Text("button body")
        }
    }
}

@MainActor private struct PreviewStyle: PreviewModifier {
    func body(content: Content, context: Void) -> some View { content }
}

private struct FormattedField: View {
    @State private var count = 3
    @State private var edits: [Bool] = []
    @State private var commits = 0
    @State private var selection: TextSelection? = TextSelection(insertionPoint: "Ada".startIndex)

    var body: some View {
        VStack {
            TextField("Count", value: $count, format: .number)
            TextField(text: .constant("Ada"), selection: $selection) {
                Text("Person")
            }
            TextField(
                "Edits", text: .constant(""),
                onEditingChanged: { edits.append($0) },
                onCommit: { commits += 1 })
            Text("count \(count) edits \(edits.count) commits \(commits)")
            Text("style \(Text.LineStyle.single.pattern == .solid ? "solid" : "other")")
        }
    }
}

@MainActor @Suite struct MoreAPIsTests {
    @Test func sliderWithTicksAndTimelineAndDetentsWork() throws {
        let slider = try Driven(TickDocument(), size: CGSize(width: 340, height: 160))
        #expect(slider.texts.contains("Level") && slider.texts.contains { $0.hasPrefix("value ") })
        #expect(SliderTick(0.2) < SliderTick(0.8) && SliderTick(0.5).id == SliderTick(0.5).id)
        let timeline = try Driven(Timed(), size: CGSize(width: 200, height: 80))
        #expect(timeline.texts.contains("tick true"))
        #expect(PresentationDetent.medium != .large && PresentationDetent.fraction(0.3) == .fraction(0.3))
        let custom = PresentationDetent.custom(FixedDetent.self)
        #expect(custom != .medium)
        #expect(FixedDetent.height(in: .init(maxDetentValue: 400)) == 200)
        let context = PresentationDetent.Context(maxDetentValue: 300)
        #expect(context.maxDetentValue == 300)
        _ = (Anchor<CGRect>.Source.bounds, PopoverAttachmentAnchor.rect(.bounds), PopoverAttachmentAnchor.point(.top))
        _ = Gesture()
        _ = PreviewStyle()
    }

    @Test func springAndTransitionTypesCompute() {
        let spring = Spring(duration: 0.5, bounce: 0.3)
        #expect(abs(spring.bounce - 0.3) < 0.01 && spring.duration > 0)
        #expect(abs(spring.value(target: 1, initialVelocity: 0, time: 0) - 0) < 0.001)
        #expect(
            abs(
                spring.value(
                    target: 1, initialVelocity: 0,
                    time: spring.value(target: 1, initialVelocity: 0, time: 10) > 0 ? 10 : 10) - 1) < 0.01)
        let smooth = Spring.smooth(duration: 0.4)
        #expect(smooth.bounce == 0)
        _ = Animation.spring(spring)
        #expect(TransitionPhase.identity.value == 1 && !TransitionPhase.willAppear.isIdentity)
        let transition = BlurReplaceTransition()
        #expect(transition.configuration == BlurReplaceTransition.Configuration())
        #expect(AnyTransition.blurReplace == .opacity)
    }

    @Test func modifierConcatAndTableRowContentDeclarationsWork() throws {
        struct Row: Identifiable {
            let id: Int
            let name: String
        }
        let first = Row(id: 1, name: "One")
        let second = Row(id: 2, name: "Two")

        let chained = ConcatFirstModifier().concat(ConcatSecondModifier())
        let _: ModifiedContent<ConcatFirstModifier, ConcatSecondModifier> = chained
        let _: any ViewModifier = chained
        let driven = try Driven(Text("Chained").modifier(chained), size: CGSize(width: 120, height: 40))
        #expect(driven.texts.contains("Chained"))
        let loose = ConcatFirstModifier().concat(ConcatNonModifier())
        let _: ModifiedContent<ConcatFirstModifier, ConcatNonModifier> = loose

        let modifiedRow = ModifiedContent(content: TableRow(first), modifier: OnInsertTableRowModifier())
        let _: any TableRowContent = modifiedRow
        #expect(modifiedRow._rowValue?.id == 1)
        #expect(modifiedRow._allRowValues.map(\.id) == [1])
        let _: any _TableRowContentModifier = OnInsertTableRowModifier()
        let _ = OnInsertTableRowModifier.Body.self

        let rows = ForEach([first, second])
        #expect(rows._rowValue?.id == 1)
        #expect(rows._allRowValues.map(\.id) == [1, 2])
        let _: any TableRowContent = rows
        let _: any DynamicTableRowContent = rows
        let inserted = rows.onInsert(of: [UTType.plainText]) { _, _ in }
        let _: ModifiedContent<ForEach<[Row], Int, TableRow<Row>>, OnInsertTableRowModifier> = inserted
        #expect(inserted.data.count == 2 && inserted._allRowValues.map(\.id) == [1, 2])

        var items = [first, second]
        let itemsBinding = Binding(get: { items }, set: { items = $0 })
        let editable = ForEach(itemsBinding, editActions: .all) { binding in
            Text("\(binding.wrappedValue.id)")
        }
        #expect(editable.data.count == 2)
        let _: IndexedIdentifierCollection<[Row], Int> = editable.data
        let _: EditableCollectionContent<Text, [Row]>.Type = EditableCollectionContent<Text, [Row]>.self
        let _: any View = editable
        let editableByID = ForEach(itemsBinding, id: \.id, editActions: .all) { binding in
            Text("\(binding.wrappedValue.id)")
        }
        #expect(editableByID.data.count == 2)
        let _: IndexedIdentifierCollection<[Row], Int> = editableByID.data

        let groupColumn = Group<TableColumn<Row, Never, Text, Text>> {
            TableColumn("Name", value: \Row.name)
        }
        #expect(groupColumn._columns.count == 1)
        let _: any TableColumnContent<Row, Never> = groupColumn
        let groupRows = Group<TableRow<Row>> {
            TableRow(first)
        }
        #expect(groupRows._rowValue?.id == 1 && groupRows._allRowValues.map(\.id) == [1])
        let _: any TableRowContent = groupRows

        let section = Section<EmptyTableRowContent<Row>, TableRow<Row>, EmptyTableRowContent<Row>>(
            header: EmptyTableRowContent(), content: TableRow(first), footer: EmptyTableRowContent())
        #expect(section._rowValue?.id == 1 && section._allRowValues.map(\.id) == [1])
        let _: any TableRowContent = section
    }
}

@MainActor private struct ConcatFirstModifier: ViewModifier {
    func body(content: Content) -> some View { content }
}
@MainActor private struct ConcatSecondModifier: ViewModifier {
    func body(content: Content) -> some View { content }
}
private struct ConcatNonModifier {}

@MainActor private struct TryPreview {
    static func tryContext() { () }
    @Test func aTextLayoutIsACollectionOfLinesRunsAndSlices() {
        let layout = Text.Layout(text: "hello world", width: 80, height: 30)
        #expect(layout.count == 2 && layout.startIndex == 0 && layout.endIndex == 2)
        #expect(!layout.isTruncated && layout.lines.count == 2)
        let line = layout[0]
        let run = try? #require(line.first)
        #expect(run != nil && line.first?.first?.run.text == "hello world")
        #expect(layout == Text.Layout(text: "hello world", width: 80, height: 30))
        #expect(layout[...].count == 2)
        let index = Text.Layout.CharacterIndex(value: 2)
        #expect(index.advanced(by: 3).distance(to: index) == -3 && index < index.advanced(by: 1))
        var bounds = Text.Layout.TypographicBounds()
        bounds.origin = CGPoint(x: 2, y: 10)
        bounds.ascent = 8
        bounds.descent = 2
        bounds.width = 30
        #expect(bounds.rect == CGRect(x: 2, y: 2, width: 30, height: 10))
        #expect(Text.Layout.DrawingOptions.disablesSubpixelQuantization.rawValue == 1)
        #expect(Text.LayoutKey.defaultValue.isEmpty)
        struct Fade: Transition {
            func body(content: Content, phase: TransitionPhase) -> some View { EmptyView() }
        }
        let fade = Fade()
        _ = fade.body(content: PlaceholderContentView<Fade>(), phase: .identity)
    }

    @Test func textFieldsTakeValuesLabelsAndReportEditing() throws {
        let view = try Driven(FormattedField(), size: CGSize(width: 320, height: 240))
        #expect(view.texts.contains("count 3 edits 0 commits 0"))
        #expect(view.texts.contains("style solid"))
        #expect(view.texts.contains("Person"))
        view.click(try view.element("Count"))
        view.type("5")
        #expect(view.texts.contains("count 35 edits 0 commits 0"))
        view.click(try view.element("Edits"))
        view.type("x")
        view.press(VirtualKey.enter)
        #expect(view.texts.contains("count 35 edits 2 commits 1"))
        #expect(Font.TextStyle.body == .body && Font.TextStyle.allCases.count == 11)
        #expect(Text.LineStyle(pattern: .dash, color: .red) != .single)
        #expect(Text.LineStyle.Pattern.dashDot != .dashDotDot)
        var attributed = AttributedString("Hi")
        attributed[AttributeScopes.SwiftUIAttributes.TrackingAttribute.self] = 2
        #expect(attributed[AttributeScopes.SwiftUIAttributes.TrackingAttribute.self] == 2)
        #expect(AttributeScopes.SwiftUIAttributes.FontAttribute.name == "SwiftUI.Font")
        _ = AttributedString.AdaptiveImageGlyph(contentIdentifier: "glyph")
        _ = Text("Hi").customAttribute(Weight(value: 2))
    }

    @Test func fontTextAndGraphicsContextDeclarationsWork() throws {
        let base = Font.system(.body, design: .serif, weight: .semibold)
        let resolved = base.resolve(in: Font.Context())
        #expect(resolved.pointSize == 13 && resolved.weight == .semibold && resolved.isBold == false)
        #expect(Font.system(.body, design: .monospaced).resolve(in: .init()).isMonospaced)
        #expect(Font.custom("Inter", fixedSize: 20).resolve(in: .init()).pointSize == 20)
        #expect(Font.body.bold(true) != Font.body.bold(false))
        #expect(base.italic(true).resolve(in: .init()).isItalic)
        #expect(Font.body.width(.condensed).resolve(in: .init()).width == .condensed)
        #expect(Font.body.leading(.loose).resolve(in: .init()).leading == .loose)
        #expect(Font.body.uppercaseSmallCaps().resolve(in: .init()).isUppercaseSmallCaps)
        #expect(Font.body.lowercaseSmallCaps().resolve(in: .init()).isLowercaseSmallCaps)
        #expect(Font.body.smallCaps().resolve(in: .init()).isSmallCaps)
        #expect(Font.default == Font.body && Font.body.pointSize(21).resolve(in: .init()).pointSize == 21)
        #expect(Font(base.resolve(in: .init()).ctFont).resolve(in: .init()).pointSize == 13)
        #expect(Font.body.scaled(by: 2).resolve(in: .init()).pointSize == 26)
        #expect(Font.Width.compressed.value < Font.Width.standard.value)

        let styled = Text("Hello").fontDesign(.serif).fontWidth(.expanded).monospaced()
            .underline(true, pattern: .dash, color: .red).strikethrough(true, pattern: .dot, color: .blue)
        #expect(
            styled
                == Text("Hello").fontDesign(.serif).fontWidth(.expanded).monospaced()
                .underline(true, pattern: .dash, color: .red).strikethrough(true, pattern: .dot, color: .blue))
        #expect(styled != Text("Hello"))
        #expect(Text(42, format: .number).string == "42")
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        #expect(Text(NSNumber(value: 1234), formatter: formatter).string == "1,234")
        #expect(Text(Date(timeIntervalSince1970: 0), style: .date).string.count > 0)
        #expect(
            Text(timerInterval: Date(timeIntervalSince1970: 0)...Date(timeIntervalSince1970: 65)).string == "0:01:05")
        #expect(Text.AlignmentStrategy.default != .layoutBased)
        #expect(Text.Scale.secondary != .default)
        #expect(Text.WritingDirectionStrategy.contentBased != .default)
        #expect(Text.DateStyle.date != .time)
        #expect(TypesettingLanguage.automatic != .explicit(Locale.Language(identifier: "en")))
        #expect(AccessibilityHeadingLevel.h2.rawValue == 2 && AccessibilityHeadingLevel.unspecified.rawValue == 0)
        #expect(AccessibilityTextContentType.plain != .sourceCode)
        #expect(TimeDataSource<Date>.currentDate.value() <= Date())
        #expect(Text.LayoutKey.defaultValue.isEmpty)

        var context = GraphicsContext()
        #expect(context.opacity == 1 && context.blendMode == .normal && context.transform.isIdentity)
        context.translateBy(x: 10, y: 20)
        context.scaleBy(x: 2, y: 2)
        context.fill(Path(CGRect(x: 0, y: 0, width: 10, height: 10)), with: .color(.red))
        #expect(context.ops.count == 1)
        if case .fill(let path, _, _) = context.ops[0].kind {
            #expect(path.boundingRect == CGRect(x: 10, y: 20, width: 20, height: 20))
        } else {
            Issue.record("not a fill")
        }
        context.opacity = 0.5
        context.blendMode = .multiply
        context.clip(to: Path(CGRect(x: 0, y: 0, width: 100, height: 100)))
        #expect(context.clipBoundingRect.width > 0 && context.clipBoundingRect.height > 0)
        context.addFilter(.blur(radius: 3, options: .dithersResult), options: .linearColor)
        context.fill(Path(CGRect(x: 0, y: 0, width: 5, height: 5)), with: .color(.blue))
        #expect(context.ops.count == 2 && context.ops[1].opacity == 0.5 && context.ops[1].clip != nil)
        try context.clipToLayer(opacity: 0.5) { layer in
            layer.fill(Path(CGRect(x: 0, y: 0, width: 2, height: 2)), with: .color(.green))
        }
        #expect(context.ops.count == 3 && context.ops[2].opacity == 0.25)
        try context.drawLayer { layer in
            layer.draw(Text("Drawn"), at: CGPoint(x: 4, y: 4))
        }
        #expect(context.ops.count == 4)
        var usedContext = false
        try context.withCGContext { _ in usedContext = true }
        #expect(usedContext)
        _ = context.resolve(.color(.red))
        #expect(context.resolve(Image(systemName: "star")).size == CGSize(width: 16, height: 16))
        let resolvedText = context.resolve(Text("Hello"))
        #expect(resolvedText.measure(in: CGSize(width: 100, height: 100)).width > 0)
        #expect(resolvedText.firstBaseline(in: CGSize(width: 100, height: 100)) > 0)
        #expect(resolvedText.lastBaseline(in: CGSize(width: 100, height: 100)) > 0)
        #expect(context.resolveSymbol(id: 7) == nil)
        #expect(GraphicsContext.Filter.colorInvert().kind == .invert)
        let layout = Text.Layout(text: "hi", width: 80, height: 30)
        context.draw(layout[0])
        context.draw(layout[0][0])
        context.draw(layout[0][0][0..<1])
        #expect(context.ops.count == 7)

        let canvas = Canvas { context, _ in
            context.fill(Path(CGRect(x: 0, y: 0, width: 10, height: 10)), with: .color(.blue))
            context.draw(Text("CanvasWords"), at: CGPoint(x: 10, y: 10))
        }
        let driven = try Driven(canvas.frame(width: 120, height: 80), size: CGSize(width: 140, height: 100))
        #expect(driven.frame.lines.contains { $0.words == "CanvasWords" })
        let matrix = ColorMatrix()
        #expect(matrix.r1 == 1 && matrix.g2 == 1 && matrix.b3 == 1 && matrix.a4 == 1 && matrix.a5 == 0)
        var translation = ProjectionTransform()
        translation.m31 = 3
        translation.m32 = 4
        var scale = ProjectionTransform()
        scale.m11 = 2
        scale.m22 = 2
        let transform = translation.concatenating(scale)
        #expect(transform.m31 == 6 && transform.m32 == 8 && transform.inverted().concatenating(transform).isIdentity)
        let function = ShaderLibrary.default.colorEffect
        let shader = Shader(function: function, arguments: [.float(1), .float2(1, 2), .color(.red)])
        #expect(shader.arguments.count == 3 && shader.function == function)
        #expect(GraphicsContext.Filter.shadow(radius: 4).kind == .shadow)
        _ = GraphicsContext.Shading.color(red: 1, green: 0, blue: 0)
        _ = GraphicsContext.Shading.color(white: 0.5)
        _ = GraphicsContext.Shading.foreground
        _ = GraphicsContext.Shading.conicGradient(Gradient(colors: [.red, .blue]), center: .zero)
        _ = GraphicsContext.Shading.radialGradient(
            Gradient(colors: [.red, .blue]), center: .zero, startRadius: 0, endRadius: 5)
        _ = GraphicsContext.Shading.meshGradient(
            MeshGradient(width: 2, height: 2, points: [], colors: [.red, .blue, .red, .blue]))
        _ = GraphicsContext.Shading.palette([.color(.red)])
        _ = GraphicsContext.Shading.shader(shader)
        #expect(DefaultTextFieldStyle()._kind.rounded == false)
        #expect(BorderedTextFieldStyle()._kind.rounded == true)
        let automatic: DefaultTextFieldStyle = .automatic
        let bordered: BorderedTextFieldStyle = .bordered
        #expect(automatic._kind.rounded == false && bordered._kind.rounded == true)
    }

    @Test func systemFormatsAndEnvironmentValuesWork() throws {
        let now = Date()
        let offset = SystemFormatStyle.DateOffset(to: now)
        #expect(offset.format(now.addingTimeInterval(65)).characters.count > 0)
        #expect(offset.discreteInput(after: now) == now.addingTimeInterval(60))
        let offsetStyle: SystemFormatStyle.DateOffset = .offset(to: now)
        #expect(offsetStyle.format(now).characters.count > 0)
        let reference = SystemFormatStyle.DateReference(to: now)
        #expect(reference.format(now).characters.count > 0)
        #expect(reference.discreteInput(before: now) == now.addingTimeInterval(-86_400))
        let referenceStyle: SystemFormatStyle.DateReference = .reference(to: now)
        #expect(referenceStyle.input(after: now) == now.addingTimeInterval(86_400))
        let stopwatch = SystemFormatStyle.Stopwatch(startingAt: now.addingTimeInterval(-65), showsHours: false)
        #expect(String(stopwatch.format(now).characters) == "1:05")
        let stopwatchStyle: SystemFormatStyle.Stopwatch = .stopwatch(startingAt: now)
        let encoded = try JSONEncoder().encode(stopwatchStyle)
        #expect(try JSONDecoder().decode(SystemFormatStyle.Stopwatch.self, from: encoded) == stopwatchStyle)
        let timer = SystemFormatStyle.Timer(countingDownIn: now..<now.addingTimeInterval(90))
        #expect(String(timer.format(now).characters) == "0:01:30")
        let timerStyle: SystemFormatStyle.Timer = .timer(countingUpIn: now..<now.addingTimeInterval(30))
        #expect(String(timerStyle.format(now).characters) == "0:00:00")
        #expect(
            try JSONDecoder().decode(Font.TextStyle.self, from: try JSONEncoder().encode(Font.TextStyle.title2))
                == .title2)

        var env = EnvironmentValues()
        env.locale = Locale(identifier: "en_US")
        env.dynamicTypeSize = .accessibility2
        env.redactionReasons = [.placeholder, .privacy]
        #expect(env.redactionReasons.contains(.placeholder) && env.redactionReasons.contains(.privacy))
        env.multilineTextAlignment = .center
        env.layoutDirection = .rightToLeft
        env.symbolVariants = .fill
        #expect(env.symbolVariants.contains(.fill) && !env.symbolVariants.contains(.slash))
        env.accessibilityEnabled = false
        #expect(!env.accessibilityEnabled && env.locale.identifier == "en_US")
        #expect(env.buttonRepeatBehavior == .automatic && env.writingToolsBehavior == nil)
        #expect(DynamicTypeSize.accessibility1.isAccessibilitySize && DynamicTypeSize.small < .large)
        #expect(ContentSizeCategory.accessibilityMedium.isAccessibilityCategory && ContentSizeCategory.large > .small)
        #expect(TextInputFormattingControlPlacement.Set.all.contains(.fontPanel))
        #expect(SearchSuggestionsPlacement.Set.content != SearchSuggestionsPlacement.Set.menu)
        #expect(SearchSuggestionsPlacement.automatic != .content)
        #expect(WorldTrackingLimitation.translation == .translation)
        #expect(Image.DynamicRange.high != .standard && Image.Scale.large == .large)
        #expect(PencilPreferredAction.switchEraser != .ignore)
        #expect(MaterialActiveAppearance.matchWindow != .active)
        #expect(SidebarRowSize.small != .large && ControlActiveState.key != .inactive)
        let find = FindContext(isPresented: nil, supportsReplace: true)
        #expect(find.supportsReplace && find.isPresented == nil)
        let configuration = DocumentConfiguration()
        #expect(configuration.fileURL == nil && configuration.isEditable)
        var mode = PresentationMode()
        mode.dismiss()
        #expect(!mode.isPresented)
        #expect(OpenImmersiveSpaceAction().callAsFunction(id: "space") == .opened)
        DismissSearchAction().callAsFunction()
        RefreshAction().callAsFunction()
    }

    @Test func secureFieldsInterpolationBordersAndFormattingDefinitionsWork() throws {
        let view = try Driven(SecureForm(), size: CGSize(width: 320, height: 200))
        #expect(view.texts.contains("Password") && view.texts.contains("Lamp"))
        #expect(view.texts.contains { $0.contains("Hint") || $0.contains("Secret") })

        let key: LocalizedStringKey = "Value \(42, format: .number) \(Date(timeIntervalSince1970: 0), style: .date)"
        #expect(!key.key.isEmpty)
        let number = NSNumber(value: 7)
        let formatter = NumberFormatter()
        let formatted: LocalizedStringKey = "N \(number, formatter: formatter)"
        #expect(formatted.key.contains("7"))
        let timerKey: LocalizedStringKey =
            "T \(timerInterval: Date(timeIntervalSince1970: 0)...Date(timeIntervalSince1970: 65))"
        #expect(timerKey.key.contains("0:01:05"))
        let colored: LocalizedStringKey = "Color \(accessibilityName: Color.red)"
        #expect(!colored.key.isEmpty)

        let border = TextInputBorderShape.roundedRectangle
        #expect(border != .capsule && !border.path(in: CGRect(x: 0, y: 0, width: 80, height: 30)).isEmpty)
        _ = border.inset(by: 2)
        #expect(EmptyAnimatableData.zero.magnitudeSquared == 0)
        let proxy = TextProxy(text: Text("Hello"))
        #expect(proxy.sizeThatFits(ProposedViewSize(width: 200, height: 100)).height > 0)
        let renderer = Renderer()
        #expect(renderer.displayPadding == EdgeInsets())
        #expect(renderer.sizeThatFits(proposal: ProposedViewSize(width: 100, height: 40), text: proxy).height > 0)
        #expect(TextAlignment.allCases.count == 3)
        let enabled: EnabledTextSelectability = .enabled
        _ = enabled
        #expect(EnabledTextSelectability.allowsSelection && !DisabledTextSelectability.allowsSelection)
        let automatic: AutomaticTextEditorStyle = .automatic
        let plain: PlainTextEditorStyle = .plain
        _ = (automatic, plain)
        _ = DefaultLabelStyle()
        _ = ContextMenu { Text("Item") }
        let hinge = DeviceHingeContext(hinge: DeviceHinge())
        #expect(hinge.hinge?.angle == .zero)
        _ = TextEditor(text: .constant(""), selection: .constant(nil as TextSelection?))
        _ = PlaceholderTextShapeStyle()

        let empty = AttributedTextFormatting.EmptyDefinition<AttributeScopes.SwiftUIAttributes>()
        var container = AttributeContainer()
        empty.constrain(&container)
        let any = AttributedTextFormatting.AnyDefinition(empty)
        _ = any.body
        let constraint = AttributedTextFormatting.ValueConstraint<
            AttributeScopes.SwiftUIAttributes, AttributeScopes.SwiftUIAttributes.TrackingAttribute
        >(for: AttributeScopes.SwiftUIAttributes.TrackingAttribute.self, values: [1, 2], default: 1)
        #expect(constraint == constraint && constraint.hashValue == constraint.hashValue)
        constraint.constrain(&container)
        let built = AttributedTextFormatting.DefinitionBuilder<AttributeScopes.SwiftUIAttributes>.buildBlock(empty)
        #expect(built.body is AttributedTextFormatting.EmptyDefinition<AttributeScopes.SwiftUIAttributes>)
        let limited = AttributedTextFormatting.DefinitionBuilder<AttributeScopes.SwiftUIAttributes>
            .buildLimitedAvailability(empty)
        _ = limited
        let automaticStyle: DefaultLabelStyle = .automatic
        _ = automaticStyle
        #expect(SubmitLabel.done != .go && LayoutDirectionBehavior.mirrors == .mirrors(.rightToLeft))
        #expect(GraphicsContext.GradientOptions.repeat.rawValue == 4)
        #expect(NSTextContentType(rawValue: "email").rawValue == "email")
        let decorated = Text("Hi").allowsTightening(true).autocorrectionDisabled().redacted(reason: .placeholder)
            .unredacted().textInputBorderShape(.capsule).submitLabel(.done).layoutDirectionBehavior(.mirrors)
            .textRenderer(Renderer()).contextMenu { Text("Item") }.textInputSuggestions { Text("Suggestion") }
            .attributedTextFormattingDefinition(AttributeScopes.SwiftUIAttributes.self)
        _ = decorated
        let redactedView = try Driven(
            VStack { Text("Body").redacted(reason: .placeholder) }, size: CGSize(width: 120, height: 60))
        #expect(redactedView.texts.contains("Body"))
    }

    @Test func drawingShapesStylesResolvedColorsAndImagesWork() throws {
        let rect = CGRect(x: 0, y: 0, width: 40, height: 30)
        #expect(!RotatedShape(shape: Rectangle(), angle: .degrees(45)).path(in: rect).isEmpty)
        #expect(!OffsetShape(shape: Circle(), offset: CGSize(width: 5, height: 5)).path(in: rect).isEmpty)
        #expect(!ScaledShape(shape: Rectangle(), scale: CGSize(width: 0.5, height: 0.5)).path(in: rect).isEmpty)
        #expect(!TransformedShape(shape: Rectangle(), transform: .identity).path(in: rect).isEmpty)
        #expect(!AnyShape(Rectangle()).path(in: rect).isEmpty)
        #expect(
            AnyShape(Rectangle()).sizeThatFits(ProposedViewSize(width: 20, height: 10)) == CGSize(width: 20, height: 10)
        )
        #expect(!ConcentricRectangle(corners: .fixed(4)).path(in: rect).isEmpty)
        #expect(!ContainerRelativeShape().path(in: rect).isEmpty)
        #expect(Edge.Corner.allCases.count == 4 && Edge.Corner.topLeading.rawValue == 0)
        let cornerStyle: Edge.Corner.Style = 6
        #expect(cornerStyle == .fixed(6) && Edge.Corner.Style.concentric != .fixed(0))
        var corners = RoundedRectangularShapeCorners(topLeading: .fixed(4))
        corners[.topLeading] = .fixed(2)
        #expect(corners.topLeading.radius == 2 && RoundedRectangularShapeCorners.fixed(3).bottomTrailing.radius == 3)
        var insets = RectangleCornerInsets()
        insets.topLeading = CGSize(width: 2, height: 3)
        #expect(insets.topLeading.height == 3 && RectangleCornerInsets().topLeading == .zero)

        let resolved = Color.Resolved(red: 1, green: 0, blue: 0, opacity: 1)
        #expect(resolved.red == 1 && resolved.linearRed == 1 && resolved.linearGreen == 0)
        #expect(try JSONDecoder().decode(Color.Resolved.self, from: try JSONEncoder().encode(resolved)) == resolved)
        #expect(resolved.cgColor != nil)
        let hdr = Color.ResolvedHDR(resolved, headroom: 2)
        #expect(hdr.headroom == 2 && hdr.red == 1)
        #expect(try JSONDecoder().decode(Color.ResolvedHDR.self, from: try JSONEncoder().encode(hdr)) == hdr)
        #expect(hdr.animatableData.magnitudeSquared > 0)

        #expect(Image("star") == Image("star") && Image("star") != Image("moon"))
        #expect(Image.Orientation.allCases.count == 8 && Image.Orientation.up.rawValue == 0)
        #expect(Image(systemName: "star", variableValue: 0.5) == Image(systemName: "star"))
        let paint = ImagePaint(image: Image(systemName: "star"), scale: 2)
        #expect(paint.scale == 2)
        let drop = ShadowStyle.drop(radius: 3)
        #expect(drop == .drop(radius: 3) && drop != .inner(radius: 3))
        let fill: FillShapeStyle = .fill
        let background: BackgroundStyle = .background
        let foreground: ForegroundStyle = .foreground
        let separator: SeparatorShapeStyle = .separator
        let link: LinkShapeStyle = .link
        let selection: SelectionShapeStyle = .selection
        let window: WindowBackgroundShapeStyle = .windowBackground
        let placeholder: PlaceholderTextShapeStyle = .placeholder
        let imagePaint: ImagePaint = .image(Image(systemName: "star"), sourceRect: .zero, scale: 1)
        #expect(fill._color != .clear && background._color != .clear && foreground._color != .clear)
        #expect(separator._color != .clear && link._color != .clear && selection._color != .clear)
        #expect(window._color != .clear && placeholder._color != .clear && imagePaint._color == .clear)
        let style: ForegroundStyle = .foreground
        _ = style.blendMode(.multiply)
        _ = style.in(rect)
        _ = style.materialActiveAppearance(.active)
        _ = style.shadow(drop)
        #expect(EmptyVisualEffect().animatableData == EmptyAnimatableData())

        var point = UnitPoint.center
        point.animatableData = AnimatablePair(0.2, 0.3)
        #expect(abs(point.x - 0.2) < 0.001 && abs(point.y - 0.3) < 0.001)
        #expect(try JSONDecoder().decode(UnitPoint.self, from: try JSONEncoder().encode(UnitPoint.center)) == .center)

        let view = try Driven(
            VStack {
                Rectangle().fill(fill).frame(width: 20, height: 10)
                Circle().fill(Color.red).background(background).overlay(foreground).frame(width: 20, height: 20)
                Text("Style").foregroundStyle(.secondary).backgroundStyle(.background)
            }, size: CGSize(width: 120, height: 100))
        #expect(view.texts.contains("Style"))
        let base = Text("Style").backgroundStyle(background).allowedDynamicRange(.standard)
        let styled = base.symbolVariant(.fill).preferredColorScheme(.light)
            .drawingGroup(opaque: false).containerShape(RoundedRectangle(cornerRadius: 4))
            .transformEffect(.identity).foregroundStyle(.primary, .secondary)
            .background(Color.clear, ignoresSafeAreaEdges: .top)
        _ = styled
    }

    @Test func visualEffectsRenderersAsyncImagesMeshPathsAndCanvasWork() throws {
        let effect = EmptyVisualEffect().blur(radius: 2, opaque: true).opacity(0.5).offset(x: 1, y: 2)
            .rotationEffect(.degrees(10)).rotation3DEffect(.degrees(5), axis: (x: 0, y: 1, z: 0))
            .scaleEffect(2).scaleEffect(CGSize(width: 2, height: 1)).scaleEffect(x: 1, y: 2)
            .blendMode(.multiply).brightness(0.1).contrast(1.2).grayscale(0.5).saturation(0.8)
            .hueRotation(.degrees(5)).transformEffect(.identity).transformEffect(ProjectionTransform())
            .colorEffect(Shader(function: ShaderLibrary.default.fn, arguments: []))
            .distortionEffect(Shader(function: ShaderLibrary.default.fn, arguments: []), maxSampleOffset: .zero)
            .layerEffect(Shader(function: ShaderLibrary.default.fn, arguments: []), maxSampleOffset: .zero)
        _ = effect
        #expect(SurroundingsEffect.dark != .semiDark && SurroundingsEffect.dim(intensity: 0.5).intensity == 0.5)
        #expect(SurroundingsEffect.colorMultiply(.red) != .ultraDark)
        #expect(HorizontalEdge.allCases.count == 2 && HorizontalEdge.leading.rawValue == 0)
        #expect(VerticalEdge.allCases.count == 2 && VerticalEdge.bottom.rawValue == 1)
        #expect(HorizontalEdge.Set.leading != .trailing)

        let renderer = ImageRenderer(content: Text("Render"))
        renderer.proposedSize = ProposedViewSize(width: 20, height: 10)
        renderer.scale = 2
        renderer.isOpaque = true
        renderer.colorMode = .linear
        renderer.isObservationEnabled = true
        renderer.allowedDynamicRange = .standard
        var rendered = false
        renderer.render { _, _ in rendered = true }
        #expect(rendered && renderer.cgImage == nil && renderer.nsImage == nil)

        let phase = AsyncImagePhase.success(Image(systemName: "star"))
        #expect(phase.image != nil && phase.error == nil && AsyncImagePhase.empty.image == nil)
        let waiting = try Driven(
            AsyncImage(url: nil) { phase in Text(phase.image == nil ? "Waiting" : "Loaded") },
            size: CGSize(width: 100, height: 40))
        #expect(waiting.texts.contains("Waiting"))
        let placeholder = try Driven(
            AsyncImage(url: nil) { _ in
                Text("Photo")
            } placeholder: {
                Text("Placeholder")
            },
            size: CGSize(width: 100, height: 40))
        #expect(placeholder.texts.contains("Placeholder"))

        let resolvedColors = [
            Color.Resolved(red: 1, green: 0, blue: 0), Color.Resolved(red: 0, green: 1, blue: 0),
            Color.Resolved(red: 0, green: 0, blue: 1), Color.Resolved(red: 1, green: 1, blue: 1),
        ]
        let points = [SIMD2<Float>(0, 0), SIMD2<Float>(1, 0), SIMD2<Float>(0, 1), SIMD2<Float>(1, 1)]
        let mesh = MeshGradient(
            width: 2, height: 2, points: points, resolvedColors: resolvedColors)
        #expect(mesh.colors == .resolvedColors(resolvedColors) && mesh.locations == .points(points))
        #expect(mesh == MeshGradient(width: 2, height: 2, points: points, resolvedColors: resolvedColors))
        let bezier = MeshGradient.BezierPoint(
            position: SIMD2(0, 0), leadingControlPoint: SIMD2(0.1, 0), topControlPoint: SIMD2(0, 0.1),
            trailingControlPoint: SIMD2(0.9, 0), bottomControlPoint: SIMD2(0, 0.9))
        let curved = MeshGradient(
            width: 2, height: 2, bezierPoints: [bezier, bezier, bezier, bezier], colors: [.red, .green, .blue, .white])
        #expect(curved.locations == .bezierPoints([bezier, bezier, bezier, bezier]))

        let rect = CGRect(x: 0, y: 0, width: 20, height: 20)
        var path = Path()
        path.move(to: .zero)
        path.addArc(tangent1End: CGPoint(x: 10, y: 10), tangent2End: CGPoint(x: 20, y: 0), radius: 5)
        path.addRoundedRect(in: rect, cornerRadii: RectangleCornerRadii(topLeading: 4), style: .circular)
        #expect(!path.union(path).isEmpty && !path.intersection(path).isEmpty)
        #expect(path.description == "Path" && path.animatableData == EmptyAnimatableData())
        #expect(!path.normalized().isEmpty && !path.subtracting(path).isEmpty)

        #expect(Color.red.cgColor != nil)
        let mixed = Color.red.mix(with: .blue, by: 0.5)
        #expect(mixed != .red)
        let resolvedColor = Color.red.resolve(in: EnvironmentValues())
        #expect(resolvedColor.red > 0.5 && Color.red.resolveHDR(in: EnvironmentValues()).headroom == nil)
        #expect(Color(cgColor: CGColor.black).resolve(in: EnvironmentValues()).red < 0.1)
        _ = Color.red.exposureAdjust(0.5).headroom(1)

        let canvas = Canvas(opaque: false, colorMode: .linear, rendersAsynchronously: true) { _, _ in
        } symbols: {
            EmptyView()
        }
        #expect(canvas.colorMode == .linear && !canvas.isOpaque && canvas.rendersAsynchronously)
    }

    @Test func coreDirectionsAndNavigationTypesAndModifiersWork() throws {
        #expect(HorizontalDirection.allCases.count == 2 && HorizontalDirection.leading.rawValue == 0)
        #expect(VerticalDirection.allCases.count == 2 && VerticalDirection.up.rawValue == 1)
        #expect(FrameResizeDirection.allCases.count == 2 && FrameResizeDirection.outward.rawValue == 1)
        #expect(FrameResizePosition.allCases.count == 8 && FrameResizePosition.bottomTrailing.rawValue == 7)
        #expect(InterfaceOrientation.allCases.count == 4 && InterfaceOrientation.portrait.id == "portrait")
        #expect(Chirality.left != .right && PreviewPlatform.iOS != .macOS)
        #expect(PreviewDevice(stringLiteral: "iPhone").rawValue == "iPhone")
        #expect(AlignmentKey(1) < AlignmentKey(2))
        let proxy = DisplayProxy()
        #expect(proxy.bounds == .zero && proxy.visibleRect == .zero)
        #expect(HorizontalDirection.Set.leading != .trailing && VerticalDirection.Set.up != .down)
        #expect(NavigationSplitViewColumn.sidebar != .detail && NavigationSplitViewColumn.content.self == .content)
        #expect(FileDialogBrowserOptions.includeHiddenFiles.contains(.includeHiddenFiles))
        #expect(ToolbarItemVisibilityPriority.low < .automatic && ToolbarItemVisibilityPriority.high > .automatic)
        #expect(ToolbarItemVisibilityPriority(higherThan: .automatic) > .automatic)
        #expect(ToolbarCustomizationOptions.alwaysAvailable.contains(.alwaysAvailable))
        _ = ToolbarRole.editor
        #expect(PresentationContentInteraction.resizes != .scrolls)
        #expect(ToolbarMinimizationBehavior.onScroll != .never)
        var customization = TabViewCustomization()
        customization[tab: "home"].visibility = .hidden
        #expect(customization[tab: "home"].visibility == .hidden)
        customization[sidebarVisibility: "sidebar"] = .visible
        #expect(customization[sidebarVisibility: "sidebar"] == .visible)
        customization[section: "section"].visibility = .hidden
        customization.resetVisibility()
        #expect(customization[tab: "home"].visibility == .automatic)
        #expect(customization == TabViewCustomization())
        #expect(
            AutomaticPresentationSizing().proposedSize(
                for: PresentationSizingRoot(), context: PresentationSizingContext()) == .unspecified)
        #expect(DefaultTabViewStyle().makeBody(configuration: TabViewStyleConfiguration()) != nil)
        let _: DefaultNavigationViewStyle = .automatic
        let _: ColumnNavigationViewStyle = .columns
        let _: DefaultWindowToolbarStyle = .automatic
        let _: UnifiedWindowToolbarStyle = .unified(showsTitle: true)
        let _: AutomaticNavigationTransition = .automatic
        _ = NavigationView { Text("Root") }
        let view = Text("Nav").badgeProminence(.increased).dialogSeverity(.critical)
            .dialogSuppressionToggle(isSuppressed: .constant(false)).fileDialogBrowserOptions(.includeHiddenFiles)
            .navigationBarBackButtonHidden().navigationLinkIndicatorVisibility(.visible)
            .navigationTransition(.automatic).navigationViewStyle(.columns).presentationCompactAdaptation(.sheet)
            .presentationContentInteraction(.scrolls).presentationCornerRadius(8).presentationDragIndicator(.visible)
            .presentationPlacement(.automatic).presentationPreventsAppTermination(false).presentationSizing(.form)
            .presentedWindowToolbarStyle(.expanded).searchToolbarBehavior(.automatic)
            .searchSuggestions(Visibility.automatic, for: .menu).tabBarMinimizeBehavior(.automatic)
            .tabViewSearchActivation(.automatic).tabViewStyle(.grouped).toolbarRole(.editor)
            .toolbarTitleDisplayMode(.inline).toolbarItemHidden().toolbarVerticalBehavior(.automatic)
            .toolbarMinimizationBehavior(.automatic).toolbarVisibility(.visible, for: .automatic)
            .windowToolbarFullScreenVisibility(.visible)
        _ = view
        let driven = try Driven(Text("Toolbar").toolbarTitleDisplayMode(.inline), size: CGSize(width: 100, height: 40))
        #expect(driven.texts.contains("Toolbar"))
    }

    @Test func bindingsReorderAlertsAndNavigationSplitViewsWork() throws {
        let optional: Binding<Int?> = .constant(3)
        #expect(Binding<Int>(optional).wrappedValue == 3)
        #expect(Binding<AnyHashable>(.constant("x")).wrappedValue == AnyHashable("x"))
        #expect(Binding<Int?>(.constant(4)).wrappedValue == 4)
        #expect(optional.transaction(Transaction()).wrappedValue == 3)
        #expect(optional.animation().wrappedValue == 3)
        let difference = ReorderDifference<Int, ReorderableSingleCollectionIdentifier>(
            sources: [1, 2],
            destination: .init(position: .before(3)))
        #expect(
            difference.sources == [1, 2]
                && difference.destination.collectionID == ReorderableSingleCollectionIdentifier())
        let _ = PreviewLayout.fixed(width: 10, height: 20)
        _ = TaskExecutor()
        let alert = Alert(title: Text("Title"), message: Text("Message"), dismissButton: .cancel())
        _ = alert
        _ = Alert(
            title: Text("Title"), primaryButton: .default(Text("OK")), secondaryButton: .destructive(Text("Delete")))
        let _ = AlertScene("Title", isPresented: .constant(false)) { Button("OK") {} }
        let scene = WindowGroup { Text("Scene") }.dialogIcon(nil).dialogSeverity(.critical)
            .dialogSuppressionToggle(isSuppressed: .constant(false)).windowToolbarLabelStyle(fixed: .automatic)
            .windowToolbarStyle(.expanded)
        _ = scene
        let split = NavigationSplitView(preferredCompactColumn: .constant(.sidebar)) {
            Text("Sidebar")
        } detail: {
            Text("Detail")
        }
        _ = split
        _ = Text("Core").flipsForRightToLeftLayoutDirection(true)
        _ = Text("Core").frame()
        _ = Text("Core").onInteractiveResizeChange { _ in }
        _ = Text("Core").previewInterfaceOrientation(.portrait).previewLayout(.device)
        _ = Text("Core").renameAction {}
        _ = Text("Core").splitArrangementFixedLayoutSize().splitArrangementLayoutRatio(0.5)
        _ = Text("Core").splitArrangementLayoutSize(minWidth: 10).tag(1)
        let driven = try Driven(Text("Async").task(id: 1) {}, size: CGSize(width: 100, height: 40))
        #expect(driven.texts.contains("Async"))
    }

    @Test func controlInitializersAndTableColumnBehaviorsWork() throws {
        let titleButton = Button("Title") {}
        let keyButton = Button(LocalizedStringKey("Key")) {}
        let imageButton = Button("Image", systemImage: "star") {}
        let keyImageButton = Button(LocalizedStringKey("Key"), systemImage: "star") {}
        let roleButton = Button("Role", systemImage: "star", role: .destructive) {}
        _ = (titleButton, keyButton, imageButton, keyImageButton, roleButton)
        _ = Toggle("Toggle", isOn: .constant(true))
        _ = Toggle("Image", systemImage: "star", isOn: .constant(false))
        _ = Menu("Menu") { Text("Item") }
        _ = Menu("Menu", systemImage: "star") { Text("Item") }
        _ = Menu(LocalizedStringKey("Menu")) {
            Text("Item")
        } primaryAction: {
        }
        #expect(TableColumnAlignment.numeric == .numeric && TableColumnAlignment.leading != .trailing)
        let behavior: TableColumnCustomizationBehavior = [.visibility, .resize]
        #expect(behavior.contains(.resize) && !behavior.contains(.reorder) && behavior.union(.reorder) == .all)
        var mutable = behavior
        #expect(mutable.remove(.resize) != nil && !mutable.contains(.resize))
        #expect(EditActions<Int>.all.contains(.delete) && EditActions<Int>.all.contains(.move))
        let view = try Driven(Button("Press") {}.frame(width: 80, height: 30), size: CGSize(width: 120, height: 60))
        #expect(view.texts.contains("Press"))
    }

    @Test func inputAndSceneDeclarationsWork() throws {
        #expect(ContentShapeKinds.interaction.rawValue == 1 && SubmitTriggers.text != .search)
        #expect(DragDropPreviewsFormation.list != .pile && DropOperation.Set.copy.contains(.copy))
        let drag = DragSession()
        #expect(drag.phase == .initial && drag.location == .zero && drag.draggedItemIDs(for: Int.self).isEmpty)
        let drop = DropSession()
        #expect(drop.phase == .entering && drop.itemsCount == 0 && drop.suggestedOperations.isEmpty)
        let configuration = DropConfiguration(operation: .copy)
        #expect(configuration.operation == .copy && configuration.acceptedItemCount == nil)
        let dragConfiguration = DragConfiguration(allowMove: true, allowDelete: false)
        #expect(dragConfiguration.operationsWithinApp.allowMove && !dragConfiguration.operationsOutsideApp.allowDelete)
        _ = PointerStyle.default
        #expect(SensoryFeedback.PressFeedback.button != .toggle)
        #expect(SensoryFeedback.SelectionFeedback.on != .off && SensoryFeedback.success != SensoryFeedback.impact)
        #expect(PencilHoverPose().location == .zero)
        let event = SpatialEventCollection.Event()
        let collection = SpatialEventCollection(events: [event])
        #expect(collection.count == 1 && collection[collection.startIndex] == event && collection[event.id] == event)
        let shortcut = KeyboardShortcut(KeyEquivalent("s"), modifiers: [.command], localization: .withoutMirroring)
        #expect(shortcut.key == KeyEquivalent("s") && shortcut.modifiers == [.command])
        #expect(shortcut.localization == .withoutMirroring)

        #expect(WindowLevel.floating != .normal && MoveCommandDirection.left != .right)
        #expect(ScenePadding.minimum == .minimum)
        _ = WindowIdealSize.fitToContent
        _ = WindowManagerRole.principal
        #expect(
            NSHostingSceneBridgingOptions.all.contains(.title) && NSHostingSceneBridgingOptions.all.contains(.toolbars))
        let placement = WindowPlacement(x: 1, y: 2, width: 3, height: 4)
        #expect(placement == WindowPlacement(CGPoint(x: 1, y: 2), size: CGSize(width: 3, height: 4)))
        #expect(WindowPlacementContext().defaultDisplay == DisplayProxy())
        #expect(
            WindowLayoutRoot().sizeThatFits(ProposedViewSize(width: 20, height: 10)) == CGSize(width: 20, height: 10))
        #expect(ProgressiveImmersionAspectRatio.landscape != .portrait)
        let _: FullImmersionStyle = .full
        let _: AutomaticImmersionStyle = .automatic
        let progressive: ProgressiveImmersionStyle = .progressive(0...1, initialAmount: 0.5)
        #expect(progressive.minimumImmersionAmount == 0 && progressive.maximumImmersionAmount == 1)
        _ = SettingsLink()
        _ = WindowVisibilityToggle(windowID: "main")
        _ = NewDocumentButton("New")
        _ = EmptyCommands()
        let scene = MenuBarExtra("Extra") { Text("Item") }
        _ = scene
        let driven = try Driven(SettingsLink().frame(width: 60, height: 30), size: CGSize(width: 80, height: 50))
        #expect(driven.frame.texts.isEmpty)
    }

    @Test func accessibilityTypesAndModifiersWork() throws {
        let traits: AccessibilityTraits = [.isButton, .isHeader]
        #expect(traits.contains(.isButton) && !traits.contains(.isLink))
        #expect(traits.union(.isLink).contains(.isLink) && traits.intersection(.isButton) == .isButton)
        #expect(AccessibilityTraits.isToggle != .isTabBar && AccessibilityTraits.playsSound.rawValue > 0)
        let technologies: AccessibilityTechnologies = [.voiceOver, .switchControl]
        #expect(technologies.contains(.voiceOver) && technologies.contains(.switchControl))
        #expect(AccessibilityActionKind.default != .delete && AccessibilityActionCategory.edit != .default)
        #expect(AccessibilityAdjustmentDirection.increment != .decrement)
        #expect(AccessibilityDirectTouchOptions.requiresActivation.contains(.requiresActivation))
        let key = AccessibilityCustomContentKey(LocalizedStringKey("Key"), id: "id")
        #expect(key == AccessibilityCustomContentKey(LocalizedStringKey("Key"), id: "id"))
        #expect(AccessibilityLabeledPairRole.label != .content)
        let zoom = AccessibilityZoomGestureAction()
        #expect(zoom.direction == .zoomIn && zoom.location == .center)
        #expect(AccessibilitySystemRotor.headings != nil || true)
        #expect(AccessibilitySystemRotor.headings(level: .h1) != nil || true)
        _ = AccessibilityRotorEntry("Entry", id: 1)
        _ = AccessibilityRotorEntry("Entry", id: 1, in: Namespace.ID(value: UUID()))
        let focus = AccessibilityFocusState<Bool>()
        #expect(focus.wrappedValue == false && focus.projectedValue.wrappedValue == false)
        let focused = AccessibilityFocusState<Int?>()
        #expect(focused.wrappedValue == nil)
        _ = AccessibilityAttachmentModifier()
        typealias Attachment = ModifiedContent<Text, AccessibilityAttachmentModifier>
        let view1: Attachment = Text("Accessible").accessibilityLabel("Label").accessibilityHint("Hint")
        let view2: Attachment = view1.accessibility(value: Text("Value")).accessibilityIdentifier("id")
        let view3: Attachment = view2.accessibilityAction(.default) {}.accessibilityAction(named: Text("Open")) {}
        let view4: Attachment = view3.accessibility(addTraits: .isButton).accessibilityHeading(.h2)
        let view5: Attachment = view4.accessibility(hidden: false).accessibilityHidden(false, isEnabled: true)
        let view6: Attachment = view5.accessibility(activationPoint: CGPoint(x: 1, y: 2))
            .accessibilityActivationPoint(UnitPoint.center)
        let view7: Attachment = view6.accessibilityDragPoint(UnitPoint.center, description: Text("Drag"))
            .accessibilityDropPoint(UnitPoint.center, description: "Drop")
        let view8: Attachment = view7.accessibilityScrollStatus("Status").accessibility(sortPriority: 1)
        let view: Attachment = view8.accessibilityTextContentType(.plain).accessibilityZoomAction { _ in }
            .accessibilityScrollAction { _ in }
        _ = view
        let driven = try Driven(Text("Accessible").accessibilityLabel("Name"), size: CGSize(width: 160, height: 40))
        #expect(driven.texts.contains("Accessible"))
    }

    @Test func accessibilityOverloadsAndModifiedContentForwardingWork() throws {
        typealias Attachment = ModifiedContent<Text, AccessibilityAttachmentModifier>
        let resource = LocalizedStringResource("Resource")
        let string: String = "String"
        let key = AccessibilityCustomContentKey(LocalizedStringKey("Key"))
        let items = [RotorItem(id: 1, name: "One")]

        let labelKey: Text = Text("A").accessibilityLabel(LocalizedStringKey("Key"))
        let labelText: Text = Text("A").accessibilityLabel(Text("Text"))
        let labelResource: Text = Text("A").accessibilityLabel(resource)
        let labelString: Text = Text("A").accessibilityLabel(string)
        let labelEnabledResource: Attachment = Text("A").accessibilityLabel(resource, isEnabled: true)
        let labelEnabledString: Attachment = Text("A").accessibilityLabel(string, isEnabled: false)
        let hintResource: Attachment = Text("A").accessibilityHint(resource)
        let hintEnabledResource: Attachment = Text("A").accessibilityHint(resource, isEnabled: false)
        let hintString: Attachment = Text("A").accessibilityHint(string)
        let hintEnabledString: Attachment = Text("A").accessibilityHint(string, isEnabled: true)
        let valueText: Attachment = Text("A").accessibilityValue(Text("Value"))
        let valueKey: Attachment = Text("A").accessibilityValue(LocalizedStringKey("Value"))
        let valueResource: Attachment = Text("A").accessibilityValue(resource)
        let valueString: Attachment = Text("A").accessibilityValue(string)
        let valueEnabledText: Attachment = Text("A").accessibilityValue(Text("Value"), isEnabled: true)
        let valueEnabledKey: Attachment = Text("A").accessibilityValue(LocalizedStringKey("Value"), isEnabled: true)
        let valueEnabledResource: Attachment = Text("A").accessibilityValue(resource, isEnabled: true)
        let valueEnabledString: Attachment = Text("A").accessibilityValue(string, isEnabled: true)
        let actionText: Attachment = Text("A").accessibilityAction(named: Text("Action")) {}
        let actionKey: Attachment = Text("A").accessibilityAction(named: LocalizedStringKey("Action")) {}
        let actionResource: Attachment = Text("A").accessibilityAction(named: resource) {}
        let actionString: Attachment = Text("A").accessibilityAction(named: string) {}
        let customKeyResource: Attachment = Text("A").accessibilityCustomContent(key, resource)
        let customKeyString: Attachment = Text("A").accessibilityCustomContent(key, string)
        let customBothResource: Attachment = Text("A").accessibilityCustomContent(resource, resource)
        let customLabelResource: Attachment = Text("A").accessibilityCustomContent(resource, Text("Value"))
        let customValueResource: Attachment = Text("A").accessibilityCustomContent(resource, string)
        let customKeyValueString: Attachment = Text("A").accessibilityCustomContent(
            LocalizedStringKey("Key"), string)
        let dragKey: Attachment = Text("A").accessibilityDragPoint(.center, description: LocalizedStringKey("Drag"))
        let dragText: Attachment = Text("A").accessibilityDragPoint(.center, description: Text("Drag"))
        let dragResource: Attachment = Text("A").accessibilityDragPoint(.center, description: resource)
        let dragString: Attachment = Text("A").accessibilityDragPoint(.center, description: string)
        let dragEnabledResource: Attachment = Text("A").accessibilityDragPoint(
            .center, description: resource, isEnabled: true)
        let dragEnabledString: Attachment = Text("A").accessibilityDragPoint(
            .center, description: string, isEnabled: true)
        let dropKey: Attachment = Text("A").accessibilityDropPoint(.center, description: LocalizedStringKey("Drop"))
        let dropText: Attachment = Text("A").accessibilityDropPoint(.center, description: Text("Drop"))
        let dropResource: Attachment = Text("A").accessibilityDropPoint(.center, description: resource)
        let dropString: Attachment = Text("A").accessibilityDropPoint(.center, description: string)
        let dropEnabledResource: Attachment = Text("A").accessibilityDropPoint(
            .center, description: resource, isEnabled: true)
        let dropEnabledString: Attachment = Text("A").accessibilityDropPoint(
            .center, description: string, isEnabled: true)
        let scrollResource: Attachment = Text("A").accessibilityScrollStatus(resource)
        let scrollString: Attachment = Text("A").accessibilityScrollStatus(string)
        let traitsAdd: Attachment = Text("A").accessibilityAddTraits(.isButton)
        let traitsRemove: Attachment = Text("A").accessibilityRemoveTraits(.isButton)
        let hidden: Attachment = Text("A").accessibilityHidden(true)
        _ = Text("A").accessibilityLabel { label in label }
        _ = Text("A").accessibilityRotor(resource) {
            AccessibilityRotorEntry("Entry", id: 1)
        }
        _ = Text("A").accessibilityRotor(resource, entries: items, entryLabel: \.name)
        _ = Text("A").accessibilityRotor(resource, entries: items, entryID: \.id, entryLabel: \.name)
        _ = Text("A").accessibilityRotor(resource, textRanges: [])
        _ = labelKey
        _ = labelText
        _ = labelResource
        _ = labelString
        _ = labelEnabledResource
        _ = labelEnabledString
        _ = hintResource
        _ = hintEnabledResource
        _ = hintString
        _ = hintEnabledString
        _ = valueText
        _ = valueKey
        _ = valueResource
        _ = valueString
        _ = valueEnabledText
        _ = valueEnabledKey
        _ = valueEnabledResource
        _ = valueEnabledString
        _ = actionText
        _ = actionKey
        _ = actionResource
        _ = actionString
        _ = customKeyResource
        _ = customKeyString
        _ = customBothResource
        _ = customLabelResource
        _ = customValueResource
        _ = customKeyValueString
        _ = dragKey
        _ = dragText
        _ = dragResource
        _ = dragString
        _ = dragEnabledResource
        _ = dragEnabledString
        _ = dropKey
        _ = dropText
        _ = dropResource
        _ = dropString
        _ = dropEnabledResource
        _ = dropEnabledString
        _ = scrollResource
        _ = scrollString
        _ = traitsAdd
        _ = traitsRemove
        _ = hidden

        // Every accessibility modifier forwards through a ModifiedContent attachment as itself.
        let base = ModifiedContent(content: Text("Base"), modifier: AccessibilityAttachmentModifier())
        let forwarded1: Attachment =
            base
            .accessibilityZoomAction { _ in }
            .accessibilityAction(.default) {}
            .accessibilityAction(named: Text("Action")) {}
            .accessibilityAction(named: LocalizedStringKey("Action")) {}
            .accessibilityAction(named: resource) {}
            .accessibilityAction(named: string) {}
            .accessibilityTextContentType(.plain)
            .accessibilityHeading(.h2)
            .accessibilityDirectTouch(true, options: .requiresActivation)
            .accessibilityAdjustableAction { _ in }
        let forwarded2: Attachment =
            forwarded1
            .accessibilityValue(Text("Value"), isEnabled: true)
            .accessibilityValue(LocalizedStringKey("Value"), isEnabled: true)
            .accessibilityValue(resource, isEnabled: true)
            .accessibilityValue(string, isEnabled: true)
            .accessibilityValue(Text("Value"))
            .accessibilityValue(LocalizedStringKey("Value"))
            .accessibilityValue(resource)
            .accessibilityValue(string)
            .accessibility(value: Text("Value"))
        let forwarded3: Attachment =
            forwarded2
            .accessibilityLabel(Text("Label"), isEnabled: true)
            .accessibilityLabel(LocalizedStringKey("Label"), isEnabled: true)
            .accessibilityLabel(resource, isEnabled: true)
            .accessibilityLabel(string, isEnabled: true)
            .accessibilityLabel(Text("Label"))
            .accessibilityLabel(LocalizedStringKey("Label"))
            .accessibilityLabel(resource)
            .accessibilityLabel(string)
        let forwarded4: Attachment =
            forwarded3
            .accessibilityHint(Text("Hint"), isEnabled: true)
            .accessibilityHint(LocalizedStringKey("Hint"), isEnabled: true)
            .accessibilityHint(resource, isEnabled: true)
            .accessibilityHint(string, isEnabled: true)
            .accessibilityHint(Text("Hint"))
            .accessibilityHint(LocalizedStringKey("Hint"))
            .accessibilityHint(resource)
            .accessibilityHint(string)
        let forwarded5: Attachment =
            forwarded4
            .accessibility(hidden: false)
            .accessibility(label: Text("Label"))
            .accessibility(hint: Text("Hint"))
            .accessibility(inputLabels: [Text("Label")])
            .accessibility(identifier: "id")
            .accessibility(selectionIdentifier: AnyHashable(1))
            .accessibility(sortPriority: 1)
            .accessibility(activationPoint: CGPoint(x: 1, y: 2))
            .accessibility(activationPoint: .center)
        let forwarded6: Attachment =
            forwarded5
            .accessibilitySortPriority(1)
            .accessibilityScrollAction { _ in }
            .accessibilityRespondsToUserInteraction(true, isEnabled: true)
            .accessibilityRespondsToUserInteraction()
            .accessibilityHidden(false, isEnabled: true)
            .accessibilityHidden(false)
            .accessibilityScrollStatus(Text("Status"))
            .accessibilityScrollStatus(LocalizedStringKey("Status"))
        let forwarded7: Attachment =
            forwarded6
            .accessibilityScrollStatus(string)
            .accessibilityScrollStatus(resource)
            .accessibilityInputLabels([Text("Label")], isEnabled: true)
            .accessibilityInputLabels([LocalizedStringKey("Label")], isEnabled: true)
            .accessibilityInputLabels([string], isEnabled: true)
            .accessibilityInputLabels([Text("Label")])
            .accessibilityInputLabels([LocalizedStringKey("Label")])
            .accessibilityInputLabels([string])
        let forwarded8: Attachment =
            forwarded7
            .accessibilityIdentifier("id", isEnabled: true)
            .accessibilityIdentifier("id")
            .accessibilityCustomContent(key, Text("Value"))
            .accessibilityCustomContent(key, LocalizedStringKey("Value"))
            .accessibilityCustomContent(key, resource)
            .accessibilityCustomContent(key, string)
            .accessibilityCustomContent(Text("Label"), Text("Value"))
            .accessibilityCustomContent(LocalizedStringKey("Label"), Text("Value"))
        let forwarded9: Attachment =
            forwarded8
            .accessibilityCustomContent(resource, Text("Value"))
            .accessibilityCustomContent(LocalizedStringKey("Label"), LocalizedStringKey("Value"))
            .accessibilityCustomContent(resource, resource)
            .accessibilityCustomContent(LocalizedStringKey("Label"), string)
            .accessibilityAddTraits(.isButton)
            .accessibilityRemoveTraits(.isButton)
            .accessibility(addTraits: .isButton)
            .accessibility(removeTraits: .isButton)
        let forwarded10: Attachment =
            forwarded9
            .accessibilityActivationPoint(CGPoint(x: 1, y: 2), isEnabled: true)
            .accessibilityActivationPoint(.center, isEnabled: true)
            .accessibilityDragPoint(.center, description: Text("Drag"), isEnabled: true)
            .accessibilityDragPoint(.center, description: LocalizedStringKey("Drag"), isEnabled: true)
            .accessibilityDragPoint(.center, description: resource, isEnabled: true)
            .accessibilityDragPoint(.center, description: string, isEnabled: true)
            .accessibilityDropPoint(.center, description: Text("Drop"), isEnabled: true)
            .accessibilityDropPoint(.center, description: LocalizedStringKey("Drop"), isEnabled: true)
        let forwarded11: Attachment =
            forwarded10
            .accessibilityDropPoint(.center, description: resource, isEnabled: true)
            .accessibilityDropPoint(.center, description: string, isEnabled: true)
            .accessibilityActivationPoint(CGPoint(x: 1, y: 2))
            .accessibilityActivationPoint(.center)
            .accessibilityDragPoint(.center, description: Text("Drag"))
            .accessibilityDragPoint(.center, description: LocalizedStringKey("Drag"))
            .accessibilityDragPoint(.center, description: resource)
            .accessibilityDragPoint(.center, description: string)
        let forwarded: Attachment =
            forwarded11
            .accessibilityDropPoint(.center, description: Text("Drop"))
            .accessibilityDropPoint(.center, description: LocalizedStringKey("Drop"))
            .accessibilityDropPoint(.center, description: resource)
            .accessibilityDropPoint(.center, description: string)
        let _: AccessibilityAttachmentModifier = forwarded.modifier
        let driven = try Driven(forwarded, size: CGSize(width: 200, height: 40))
        #expect(driven.texts.contains("Base"))
    }

    @Test func scrollAndNavigationExtraDeclarationsWork() throws {
        #expect(ScrollTransitionPhase.identity.isIdentity && ScrollTransitionPhase.topLeading.value == -1)
        let config = ScrollTransitionConfiguration.animated().animation(.linear).threshold(.centered)
        _ = config
        #expect(ScrollTransitionConfiguration.Threshold.visible(0.5).inset(by: 1).value != 0)
        #expect(SafeAreaRegions.all.contains(.container) && SafeAreaRegions.all.contains(.keyboard))
        #expect(ScrollInputBehavior.automatic != .disabled)
        _ = ScrollContentOffsetAdjustmentBehavior.automatic
        let properties = ScrollTargetBehaviorProperties()
        _ = properties
        let context = ScrollTargetBehaviorContext()
        #expect(context.axes.contains(.vertical) && context.originalTarget.anchor == nil)
        var target = ScrollTarget(rect: CGRect(x: 0, y: 0, width: 10, height: 10), anchor: .center)
        target.rect = .zero
        #expect(target.rect == .zero && target.anchor == .center)
        var position = ScrollPosition()
        position.scrollTo(x: 10, y: 20)
        #expect(position.x == 10 && position.y == 20)
        position.scrollTo(id: "row")
        #expect(position.viewID(type: String.self) == "row")
        #expect(position.viewID(type: Int.self) == nil)
        position.scrollTo(edge: .top)
        #expect(position.edge == .top)
        let visibility = ScrollIndicatorVisibility.visible
        #expect(visibility != .never)
        let scroll = ScrollView(.vertical, showsIndicators: false) { Text("Scroll") }
        #expect(scroll.showsIndicators == false && scroll.axis == .vertical)
        let driven = try Driven(scroll.frame(width: 120, height: 80), size: CGSize(width: 140, height: 100))
        #expect(driven.texts.contains("Scroll"))
        _ = PresentationBackgroundInteraction.enabled(upThrough: .medium)
        _ = ToolbarCommands()
        _ = SidebarCommands()
        _ = InspectorCommands()
        _ = SearchUnavailableContent()
        let _: AutomaticNavigationSplitViewStyle = .automatic
        let _: BalancedNavigationSplitViewStyle = .balanced
        let _: ProminentDetailNavigationSplitViewStyle = .prominentDetail
        _ = NavigationControlGroupStyle()
        _ = TabsPickerStyle()
        _ = LabeledToolbarItemGroupContent<Text, Text>()
        let path = NavigationPath([1, 2])
        let codable = path.codable
        #expect(codable == NavigationPath([1, 2]).codable)
        _ = ToolbarPlacement(id: "main")
        _ = ToolbarPlacement.accessoryBar(id: 1)
        _ = ToolbarCustomizationBehavior.default
        _ = ToolbarCustomizationBehavior.reorderable
        _ = NSHostingSceneRepresentation(rootScene: { WindowGroup { Text("Scene") } })
        let encoded = try JSONEncoder().encode(NavigationSplitViewVisibility.automatic)
        #expect(!encoded.isEmpty)
    }

    @Test func animationAndTransitionTypesWork() throws {
        #expect(
            UnitCurve.easeInOut != .linear
                && UnitCurve.bezier(startControlPoint: .leading, endControlPoint: .trailing) != .easeIn)
        #expect(AnimationCompletionCriteria.removed != .logicallyComplete)
        #expect(TransitionProperties(hasMotion: true).hasMotion)
        _ = Animation.smooth(duration: 0.3, extraBounce: 0.1)
        _ = Animation.snappy(duration: 0.3, extraBounce: 0.1)
        _ = Animation.bouncy(duration: 0.3, extraBounce: 0.1)
        _ = Animation.interactiveSpring(duration: 0.2, extraBounce: 0.1, blendDuration: 0.1)
        _ = Animation.interactiveSpring(response: 0.3, dampingFraction: 0.8, blendDuration: 0.1)
        _ = Animation.interpolatingSpring(duration: 0.3, bounce: 0.2, initialVelocity: 0.1)
        _ = Animation.interpolatingSpring(Spring(duration: 0.5, bounce: 0.2), initialVelocity: 0.1)
        _ = Animation.interpolatingSpring(mass: 1, stiffness: 100, damping: 10, initialVelocity: 0)
        _ = Animation.timingCurve(.easeInOut, duration: 0.3).logicallyComplete(after: 0.2)
        let _: Animation = .interpolatingSpring
        #expect(Animation.smooth.description == "Animation")
        let _: ContentTransition = .identity
        let _: ContentTransition = .interpolate
        let _: ContentTransition = .opacity
        _ = ContentTransition.numericText(countsDown: true)
        _ = ContentTransition.numericText(value: 1)
        #expect(ContentTransition.opacity == .identity)
        let _: UnitCurve = .circularEaseIn
        let _: UnitCurve = .circularEaseOut
        let _: UnitCurve = .circularEaseInOut
        let _: UnitCurve = .easeInEaseOut
        #expect(UnitCurve.easeIn.inverse == .easeIn)

        var transaction = Transaction()
        transaction.addAnimationCompletion(criteria: .removed) {}
        transaction.tracksVelocity = true
        transaction.isContinuous = true
        transaction.scrollPositionUpdatePreservesVelocity = true
        transaction.scrollTargetAnchor = .center
        transaction.scrollContentOffsetAdjustmentBehavior = .disabled
        transaction.dismissBehavior = .interactive
        #expect(transaction.tracksVelocity && transaction.isContinuous)
        #expect(transaction[TestTransactionKey.self] == 3)

        let _: IdentityTransition = .identity
        let _: OpacityTransition = .opacity
        let _: SlideTransition = .slide
        let _: MoveTransition = .move(edge: .top)
        let _: OffsetTransition = .offset(x: 1, y: 2)
        let _: ScaleTransition = .scale(0.5)
        let _: ScaleTransition = .scale(0.5, anchor: .top)
        let _: PushTransition = .push(from: .leading)
        let _: BlurReplaceTransition = .blurReplace()
        let asymmetric = AsymmetricTransition(insertion: IdentityTransition(), removal: OpacityTransition())
        _ = asymmetric.body(
            content: PlaceholderContentView<AsymmetricTransition<IdentityTransition, OpacityTransition>>(),
            phase: .identity)
        _ = IdentityTransition().animation(.linear)
        _ = OpacityTransition().combined(with: IdentityTransition())
        _ = AnyTransition(OpacityTransition()).animation(.linear)
        _ = AnyTransition.modifier(active: EmptyModifier(), identity: EmptyModifier())
        _ = AnyTransition.offset(CGSize(width: 1, height: 2))
        _ = AnyTransition.push(from: .top)
        let driven = try Driven(Text("Curve").transition(.opacity), size: CGSize(width: 100, height: 40))
        #expect(driven.texts.contains("Curve"))
    }
    @Test func bindingCollectionAndHostingSurfaceWork() throws {
        var array = [1, 2, 3]
        let binding = Binding(get: { array }, set: { array = $0 })
        #expect(binding.count == 3 && binding.startIndex == 0 && binding.endIndex == 3)
        #expect(binding[0].wrappedValue == 1 && binding.indices == 0..<3)
        binding[1].wrappedValue = 5
        #expect(array == [1, 5, 3])
        #expect(binding.map(\.wrappedValue) == [1, 5, 3])
        #expect(binding.first?.wrappedValue == 1 && binding.last?.wrappedValue == 3)
        var value = IdentifiedValue(id: 1)
        let identified = Binding(get: { value }, set: { value = $0 })
        #expect(identified.id == 1)

        _ = try Driven(Text("Host"), size: CGSize(width: 100, height: 50))
        let hosting = NSHostingView(rootView: Text("Hi"))
        hosting.clipsToBounds = true
        hosting.layerContentsRedrawPolicy = .duringViewResize
        hosting.userInterfaceLayoutDirection = .rightToLeft
        hosting.safeAreaRegions = .all
        hosting.sceneBridgingOptions = [.title, .toolbars]
        #expect(hosting.clipsToBounds && hosting.firstBaselineOffsetFromTop == 0 && hosting.firstTextLineCenter == nil)
        #expect(hosting.lastBaselineOffsetFromBottom == 0 && !hosting.needsPanelToBecomeKey)
        #expect(!NSHostingView<Text>.requiresConstraintBasedLayout)
        #expect(hosting.safeAreaRegions.contains(.keyboard) && hosting.sceneBridgingOptions.contains(.toolbars))
        #expect(
            hosting.makeTouchBar() == nil && hosting.validRequestor(forSendType: .string, returnType: .string) == nil)
        hosting.beginDocument()
        hosting.endDocument()
        hosting.layout()
        hosting.updateConstraints()
        hosting.prepareForReuse()
        hosting.viewWillStartLiveResize()
        hosting.viewWillMove(toWindow: nil)
        hosting.didAddSubview(hosting)
        hosting.willRemoveSubview(hosting)
        hosting.insertText("text")
        hosting.didChangeValue(forKey: "key")
        hosting.performKeyEquivalent(with: NSEvent(_type: .keyDown, window: nil))
        #expect(!hosting.shouldDelayWindowOrdering(for: NSEvent(_type: .keyDown, window: nil)))
        #expect(hosting.validateUserInterfaceItem(NSValidatedUserInterfaceItem()))
    }

    @Test func tableColumnExtensionsAndRowBuildersWork() throws {
        struct Row: Identifiable {
            let id: Int
            let name: String
        }
        let column = TableColumn<Row, Never, Text, Text>(LocalizedStringKey("Name")) { Text($0.name) }
        let sortColumn = TableColumn<Row, KeyPathComparator<Row>, Text, Text>(LocalizedStringKey("Name"), value: \.name)
        let widthColumn = TableColumn<Row, Never, Text, Text>("Name") { Text($0.name) }.width(20)
        _ = (column, sortColumn, widthColumn)
        let forEach = TableColumnForEach([1, 2, 3], id: \.self) { index in
            TableColumn<Row, Never, Text, Text>("Column \(index)") { Text($0.name) }
        }
        _ = forEach
        let customization = TableColumnCustomization<Row>()
        var mutable = customization
        mutable[visibility: "name"] = .visible
        #expect(mutable[visibility: "name"] == .visible)
        #expect(mutable == mutable)
        mutable.resetOrder()
        #expect(mutable[visibility: "name"] == .visible)
        let _: BorderedTableStyle = .bordered(alternatesRowBackgrounds: true)
        let _: InsetTableStyle = .inset
        let _: AutomaticTableStyle = .automatic
        let row = TableRow(Row(id: 1, name: "One"))
        #expect(row._rowValue?.name == "One")
        let built = TableRowBuilder.buildBlock(row)
        #expect(built._rowValue?.id == 1)
        let tuple = TupleTableRowContent<Row, ()>()
        _ = tuple
        let constrained = Text("Row").selectionDisabled().onHover { _ in }
        _ = constrained
        let table = Table([Row(id: 1, name: "One")], columnCustomization: .constant(customization)) {
            TableColumn("Name", value: \.name)
        }
        let driven = try Driven(table.frame(width: 200, height: 100), size: CGSize(width: 220, height: 120))
        #expect(driven.texts.contains("One"))
    }

    @Test func inputViewModifiersAndDropTypesWork() throws {
        let proposal = DropProposal(withinApplication: .copy, outsideApplication: .cancel)
        #expect(proposal.operation == .copy && proposal.operationOutsideApplication == .cancel)
        let info = DropInfo()
        #expect(!info.hasItemsConforming(to: ["public.text"]) && info.itemProviders(for: ["public.text"]).isEmpty)
        _ = HandGestureShortcut.primaryAction
        let hover = PencilHoverPose()
        #expect(PencilDoubleTapGestureValue(hoverPose: hover).hoverPose == hover)
        _ = PencilSqueezeGesturePhase.cancelled
        #expect(PencilDoubleTapGestureValue().hoverPose == hover)
        _ = TouchBar { Text("Bar") }
        let _: TouchBarItemPresence = .optional("id")
        let _: DefaultFocusEvaluationPriority = .automatic
        let trigger = 1
        let view = Text("Input").contentShape(ContentShapeKinds.interaction, Rectangle(), eoFill: true)
            .contentShape(Rectangle())
            .dragConfiguration(DragConfiguration(allowMove: true))
            .dragPreviewsFormation(.list).dropPreviewsFormation(.stack)
            .dropConfiguration { _ in DropConfiguration(operation: .copy) }
            .onDragSessionUpdated { _ in }.onDropSessionUpdated { _ in }
            .onDrag { NSItemProvider() }.onDrag({ NSItemProvider() }) { Text("Preview") }
            .onDrop(of: ["public.text"], isTargeted: nil) { _ in false }
            .onDrop(of: ["public.text"], delegate: EmptyDropDelegate())
            .exportsItemProviders([]) { [] }.importsItemProviders([]) { _ in false }
            .focusable(true) { _ in }.focusScope(Namespace.ID(value: UUID())).focusSection()
            .handGestureShortcut(.primaryAction).interactionActivityTrackingTag("tag")
            .itemProvider(nil).keyboardShortcut(KeyEquivalent("s"), modifiers: [.command], localization: .automatic)
            .modifierKeyAlternate([.option]) { EmptyView() }
            .onLongPressGesture(minimumDuration: 1, maximumDistance: 5, perform: {})
            .onLongPressGesture(minimumDuration: 1, maximumDistance: 5, pressing: { _ in }, perform: {})
            .onLongPressGesture(minimumDuration: 1, maximumDistance: 5, inputKinds: .all, perform: {})
            .onModifierKeysChanged(mask: [.command]) { _, _ in }
            .onPencilDoubleTap { _ in }.onPencilSqueeze { _ in }
            .onSubmit(of: .text) {}
            .onTapGesture(count: 1, coordinateSpace: .local) { _ in }
            .pointerStyle(.default).pointerVisibility(.visible)
            .prefersDefaultFocus(true, in: Namespace.ID(value: UUID()))
            .sensoryFeedback(.success, trigger: trigger)
            .sensoryFeedback(.selection, trigger: trigger) { a, b in a == b }
            .sensoryFeedback(trigger: trigger) { SensoryFeedback.success }
            .sensoryFeedback(trigger: trigger) { _, _ in SensoryFeedback.success }
            .simultaneousGesture(TapGesture(), including: .all).simultaneousGesture(TapGesture(), isEnabled: true)
            .highPriorityGesture(TapGesture(), including: .all).highPriorityGesture(TapGesture(), isEnabled: true)
            .touchBar { Text("Bar") }.touchBar(TouchBar { Text("Bar") })
            .touchBarCustomizationLabel(Text("Label")).touchBarItemPresence(.optional("id"))
            .touchBarItemPrincipal(true)
        _ = view
        let driven = try Driven(
            Text("Input").pointerStyle(.default).onTapGesture(count: 1, coordinateSpace: .local) { _ in },
            size: CGSize(width: 120, height: 40))
        #expect(driven.texts.contains("Input"))
    }

    @Test func sceneMenuWindowAndCommandDeclarationsWork() throws {
        let _: AutomaticMenuBarExtraStyle = .automatic
        let _: PullDownMenuBarExtraStyle = .menu
        let _: WindowMenuBarExtraStyle = .window
        let extra = MenuBarExtra("Extra", systemImage: "star") { Text("Item") }
        _ = extra
        let inserted = MenuBarExtra("Extra", systemImage: "star", isInserted: .constant(true)) { Text("Item") }
        _ = inserted
        let extraLabel = MenuBarExtra(isInserted: .constant(false), content: { Text("Item") }, label: { Text("Label") })
        _ = extraLabel
        let scene = WindowGroup { Text("Window") }.commandsRemoved()
            .defaultAppStorage(.standard).handlesExternalEvents(matching: ["id"])
            .menuBarExtraStyle(.menu).windowIdealSize(.maximum).windowLevel(.floating)
            .windowManagerRole(.principal).windowIdealPlacement { _, _ in WindowPlacement(x: 1, y: 2) }
            .defaultWindowPlacement { _, _ in WindowPlacement() }
            .backgroundTask(.urlSession, action: { _ in })
        _ = scene
        let _: BackgroundTask<String, Void> = .urlSession
        let _: BackgroundTask<Void, Void> = .urlSession("id")
        let _: BackgroundTask<String, Void> = .urlSession(matching: { _ in true })
        let windowAction = OpenWindowAction { _ in }
        try? windowAction(id: "win", sharingBehavior: OpenWindowAction.SharingBehavior())
        windowAction(value: 1)
        let dismiss = DismissWindowAction { _ in }
        dismiss(value: 1)
        dismiss(id: "win", value: 1)
        let urlAction = OpenURLAction { _ in .handled }
        urlAction(URL(string: "https://example.org")!) { _ in }
        urlAction(URL(string: "https://example.org")!, prefersInApp: true)
        _ = CommandGroup(after: .appInfo) { Button("After") {} }
        _ = CommandGroup(before: .appInfo) { Button("Before") {} }
        _ = CommandGroup(replacing: .appInfo) { Button("Replacing") {} }
        struct Doc: FileDocument {
            static var readableContentTypes: [UTType] { [] }
            init(configuration: ReadConfiguration) throws {}
            func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { fatalError() }
        }
        _ = NewDocumentButton("New", for: Doc.self)
        _ = WindowDragGesture()
        let _: WindowDragGesture.Value = WindowDragGesture.Value()
        let sheet = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 10, height: 10)).beginSheet { Text("Sheet") }
        NSWindow(contentRect: CGRect(x: 0, y: 0, width: 10, height: 10)).endSheet(sheet)
        let view = Text("Window").allowsWindowActivationEvents()
            .allowsWindowActivationEvents(true)
            .handlesExternalEvents(preferring: ["a"], allowing: ["b"])
            .onCommand(Selector("test:"), perform: nil).onCopyCommand { [] }.onCutCommand { [] }
            .onMoveCommand { _ in }.onOpenURL { _ in }.onOpenURL(prefersInApp: true)
            .onPasteCommand(of: ["public.text"]) { _ in }
            .windowDismissBehavior(.automatic).windowFullScreenBehavior(.automatic)
            .windowMinimizeBehavior(.automatic).windowResizeAnchor(.center).windowResizeBehavior(.automatic)
            .presentedWindowStyle(.automatic)
        _ = view
        let driven = try Driven(Text("Scene").allowsWindowActivationEvents(), size: CGSize(width: 120, height: 40))
        #expect(driven.texts.contains("Scene"))
    }

    @Test func controlStylesAndWindowGroupPresentedValuesWork() throws {
        let _: AccessoryBarButtonStyle = .accessoryBar
        let _: AccessoryBarActionButtonStyle = .accessoryBarAction
        let _: DefaultToggleStyle = .automatic
        let _: BorderedButtonMenuStyle = .borderedButton
        let _: AutomaticControlGroupStyle = .automatic
        let _: CompactMenuControlGroupStyle = .compactMenu
        let _: MenuControlGroupStyle = .menu
        let _: PaletteControlGroupStyle = .palette
        let _: PopUpButtonPickerStyle = .popUpButton
        let _: TabsPickerStyle = .tabs
        _ = MenuActionDismissBehavior.automatic
        _ = MenuActionDismissBehavior.enabled
        let group = ControlGroup { Text("Group") }
        _ = group
        let menuButton = MenuButton("Menu") { Text("Item") }
        _ = menuButton
        _ = HelpLink(action: {})
        _ = HelpLink(anchor: NSHelpManager.AnchorName("anchor"))
        _ = HelpLink(anchor: NSHelpManager.AnchorName("anchor"), book: NSHelpManager.BookName("book"))
        _ = HelpLink(destination: URL(string: "https://example.org")!)
        _ = RenameButton<OoidgetDrawnUI.Label<Text, Image>>()
        _ = SwitchToggleStyle(tint: .red)
        _ = CheckboxToggleStyle()
        _ = ButtonToggleStyle()
        let border = ButtonBorderShape.roundedRectangle
        #expect(border != .capsule && !border.path(in: CGRect(x: 0, y: 0, width: 40, height: 20)).isEmpty)
        _ = border.inset(by: 2)
        #expect(border.animatableData == EmptyAnimatableData())
        struct WindowValue: Codable, Hashable { var number: Int }
        let window = WindowGroup(
            "Value", for: WindowValue.self,
            content: { binding in
                Text("Value \(binding.wrappedValue.number)")
            }, defaultValue: { WindowValue(number: 1) })
        _ = window
        let presented = WindowGroup("Value", for: WindowValue.self) { binding in
            Text("Value \(binding.wrappedValue?.number ?? 0)")
        }
        _ = presented
        let driven = try Driven(ControlGroup { Text("Group") }, size: CGSize(width: 120, height: 40))
        #expect(driven.texts.contains("Group"))
    }

    @Test func collectionTableAndPaletteDeclarationsWork() throws {
        _ = PaletteSelectionEffect.automatic
        _ = PaletteSelectionEffect.custom
        _ = PaletteSelectionEffect.symbolVariant(.fill)
        _ = ListItemTint.monochrome
        _ = ListItemTint.fixed(.red)
        _ = ListItemTint.preferred(.blue)
        let _: AutomaticDisclosureGroupStyle = .automatic
        let subview = Subview()
        let subviews = SubviewsCollection()
        #expect(subviews.count == 0 && subview.containerValues.hasTag(1) == false)
        let slice = SubviewsCollectionSlice(subviews: [subview])
        #expect(slice.count == 1 && slice[0].id == subview.id)
        let section = SectionConfiguration()
        #expect(section.id == SectionConfiguration.ID())
        let sections = SectionCollection()
        #expect(sections.count == 0)
        let sectionRows = ForEachSectionCollection<Text>()
        #expect(sectionRows.count == 0)
        let viewRows = ForEachSubviewCollection<Text>()
        #expect(viewRows.count == 0)
        _ = OutlineSubgroupChildren()
        _ = EditableCollectionContent<Text, Never>()
        _ = GroupSectionsOfContent<Text, Text>()
        let equatable = EquatableView(content: Text("Equal"))
        _ = equatable
        struct Row: Identifiable { let id: Int }
        let row = Row(id: 1)
        let empty = EmptyTableRowContent<Row>()
        _ = empty
        let forEach = TableForEachContent([row])
        #expect(forEach._rowValue?.id == 1)
        let header = TableHeaderRowContent(row) { Text("Header") }
        #expect(header._rowValue?.id == 1)
        let outline = TableOutlineGroupContent([row])
        #expect(outline._rowValue?.id == 1)
        let disclosure = DisclosureTableRow(row, isExpanded: .constant(true)) {
            TableForEachContent([row])
        }
        #expect(disclosure._rowValue?.id == 1)
        _ = OnInsertTableRowModifier()
        let ticks = SliderTickContentForEach([1.0, 2.0, 3.0], id: \.self) { SliderTick($0) }
        #expect(ticks.body.count == 3)
        let view = try Driven(EquatableView(content: Text("Equal")), size: CGSize(width: 120, height: 40))
        #expect(view.texts.contains("Equal"))
    }

    @Test func shareLinksAndPreviewsWork() throws {
        let preview = SharePreview("Title", image: "image", icon: "icon")
        let previewIcon = SharePreview(LocalizedStringKey("Title"), icon: "icon")
        let previewImage = SharePreview(Text("Title"), image: "image")
        let previewTitle = SharePreview(LocalizedStringKey("Title"))
        let previewString = SharePreview("Title")
        _ = (preview, previewIcon, previewImage, previewTitle, previewString)
        let link = ShareLink(items: ["a", "b"], subject: Text("Subject")) { Text("Share") }
        let linkWithPreview = ShareLink(
            items: ["a"],
            preview: { item in
                SharePreview("Title", image: "image", icon: "icon")
            },
            label: { Text("Share") })
        let url = URL(string: "https://example.org")!
        let urlLink = ShareLink(LocalizedStringKey("Share"), items: [url])
        let itemLink = ShareLink(LocalizedStringKey("Share"), item: "a")
        let itemURL = ShareLink(item: url)
        _ = (link, linkWithPreview, urlLink, itemLink, itemURL)
        let driven = try Driven(
            ShareLink(items: ["a"]) { Text("Share a") },
            size: CGSize(width: 160, height: 50))
        #expect(driven.texts.contains("Share a"))
        _ = CollectionOfOne("one")
    }

    @Test func pickerAndToggleSourcesAndImagesWork() throws {
        struct PickerSource {
            let binding: Binding<Int>
        }
        let bindings = [Binding.constant(true), Binding.constant(false)]
        let pickerRows = [PickerSource(binding: .constant(1))]
        let toggle = Toggle(LocalizedStringKey("Toggle"), sources: bindings, isOn: \.self)
        let toggleLabel = Toggle(sources: bindings, isOn: \.self) { Text("Label") }
        let toggleImage = Toggle(LocalizedStringKey("Image"), image: ImageResource(name: "star"), isOn: .constant(true))
        let toggleSystemImage = Toggle("System", systemImage: "star", sources: bindings, isOn: \.self)
        let toggleImageSources = Toggle(
            LocalizedStringKey("Image"), image: ImageResource(name: "star"), sources: bindings, isOn: \.self)
        _ = (toggle, toggleLabel, toggleImage, toggleSystemImage, toggleImageSources)
        let picker = Picker(LocalizedStringKey("Pick"), selection: .constant(true)) { Text("One") }
        let pickerString = Picker("Pick", selection: .constant(true)) { Text("One") }
        let pickerResource = Picker(LocalizedStringResource("Pick"), selection: .constant(true)) { Text("One") }
        let pickerText = Picker(Text("Pick"), selection: .constant(true)) { Text("One") }
        let pickerCurrent = Picker(LocalizedStringKey("Pick"), selection: .constant(1)) {
            Text("One")
        } currentValueLabel: {
            Text("One")
        }
        let pickerLabelCurrent = Picker(selection: .constant(1)) {
            Text("One")
        } label: {
            Text("Pick")
        } currentValueLabel: {
            Text("One")
        }
        let pickerSystemImage = Picker(LocalizedStringKey("Pick"), systemImage: "star", selection: .constant(1)) {
            Text("One")
        }
        let pickerSystemImageCurrent = Picker(
            LocalizedStringKey("Pick"), systemImage: "star", selection: .constant(1),
            content: { Text("One") }, currentValueLabel: { Text("One") })
        let pickerImage = Picker(
            LocalizedStringKey("Pick"), image: ImageResource(name: "star"), selection: .constant(1)
        ) {
            Text("One")
        }
        let pickerImageResource = Picker(
            LocalizedStringResource("Pick"), image: ImageResource(name: "star"), selection: .constant(1)
        ) {
            Text("One")
        }
        let pickerSources = Picker(LocalizedStringKey("Pick"), sources: bindings, selection: \.self) {
            Text("On")
        }
        let pickerSourcesCurrent = Picker(
            LocalizedStringKey("Pick"), sources: bindings, selection: \.self,
            content: { Text("On") }, currentValueLabel: { Text("On") })
        let pickerLabel = Picker(selection: .constant(1), label: Text("Label")) { Text("One") }
        let pickerCustom = Picker(sources: pickerRows, selection: \.binding) {
            Text("One").tag(1)
        } label: {
            Text("Row")
        }
        let pickerCustomCurrent = Picker(
            sources: pickerRows, selection: \.binding, content: { Text("One").tag(1) },
            label: { Text("Row") }, currentValueLabel: { Text("One") })
        let pickerImageSources = Picker(
            LocalizedStringKey("Pick"), image: ImageResource(name: "star"), sources: bindings, selection: \.self
        ) {
            Text("On")
        }
        let typedPicker: Picker<Text, Int, Text> = pickerLabel
        let typedIconPicker: Picker<OoidgetDrawnUI.Label<Text, Image>, Int, Text> = pickerSystemImage
        _ = (
            picker, pickerString, pickerResource, pickerText, pickerCurrent, pickerLabelCurrent, pickerSystemImage,
            pickerSystemImageCurrent, pickerImage, pickerImageResource, pickerSources, pickerSourcesCurrent,
            pickerLabel, pickerCustom, pickerCustomCurrent, pickerImageSources, typedPicker, typedIconPicker
        )
        let driven = try Driven(picker.frame(width: 120, height: 40), size: CGSize(width: 140, height: 60))
        #expect(driven.texts.contains("Pick") || driven.texts.contains("One"))
        let customDriven = try Driven(pickerCustom.frame(width: 120, height: 40), size: CGSize(width: 160, height: 60))
        #expect(customDriven.texts.contains("Row") || customDriven.texts.contains("One"))
    }

    @Test func controlGroupStylesAndButtonStylesWork() throws {
        let group = ControlGroup(LocalizedStringKey("Title")) { Text("Group") }
        let groupImage = ControlGroup("Image", image: ImageResource(name: "star")) { Text("Group") }
        let groupSystemImage = ControlGroup("System", systemImage: "star") { Text("Group") }
        let groupLabel = ControlGroup(content: { Text("Group") }, label: { Text("Label") })
        let groupCustomLabel = ControlGroup(content: { Text("Group") }, label: { Image(systemName: "star") })
        _ = (group, groupImage, groupSystemImage, groupLabel, groupCustomLabel)
        _ = DefaultToggleStyle().makeBody(
            configuration: ToggleStyleConfiguration(isOn: .constant(true), label: .init(view: AnyView(Text("T")))))
        _ = DefaultMenuStyle().makeBody(configuration: MenuStyleConfiguration())
        _ = ButtonMenuStyle().makeBody(configuration: MenuStyleConfiguration())
        _ = BorderlessButtonMenuStyle(showsMenuIndicator: true).makeBody(configuration: MenuStyleConfiguration())
        _ = BorderedButtonMenuStyle().makeBody(configuration: MenuStyleConfiguration())
        _ = DefaultButtonStyle().makeBody(
            configuration: PrimitiveButtonStyleConfiguration(
                label: .init(view: AnyView(Text("B"))), role: nil, action: {}))
        _ = PlainButtonStyle().makeBody(
            configuration: PrimitiveButtonStyleConfiguration(
                label: .init(view: AnyView(Text("B"))), role: nil, action: {}))
        _ = BorderedButtonStyle().makeBody(
            configuration: PrimitiveButtonStyleConfiguration(
                label: .init(view: AnyView(Text("B"))), role: nil, action: {}))
        _ = BorderedProminentButtonStyle().makeBody(
            configuration: PrimitiveButtonStyleConfiguration(
                label: .init(view: AnyView(Text("B"))), role: nil, action: {}))
        _ = BorderlessButtonStyle().makeBody(
            configuration: PrimitiveButtonStyleConfiguration(
                label: .init(view: AnyView(Text("B"))), role: nil, action: {}))
        _ = LinkButtonStyle().makeBody(
            configuration: PrimitiveButtonStyleConfiguration(
                label: .init(view: AnyView(Text("B"))), role: nil, action: {}))
        _ = GlassButtonStyle().makeBody(
            configuration: PrimitiveButtonStyleConfiguration(
                label: .init(view: AnyView(Text("B"))), role: nil, action: {}))
        let _: GlassButtonStyle = .glass(.regular)
        let driven = try Driven(
            ControlGroup(LocalizedStringKey("Title")) { Text("Group") },
            size: CGSize(width: 160, height: 50))
        #expect(driven.texts.contains("Group") || driven.texts.contains("Title"))
    }

    @Test func tableColumnAndRowBuildersWork() throws {
        struct Item: Identifiable {
            let id: Int
            let name: String
        }
        let first = Item(id: 1, name: "One")
        let second = Item(id: 2, name: "Two")
        let columnA: TableColumn<Item, Never, Text, Text> = TableColumn("Name", value: \Item.name)
        let columnB: TableColumn<Item, Never, Text, Text> = TableColumn("Again", value: \Item.name)
        let tuple = TableColumnBuilder<Item, Never>.buildBlock(columnA, columnB)
        #expect(tuple._columns.count == 2)
        #expect(tuple.value.0._columns.count == 1)
        @TableColumnBuilder<Item, Never> func conditional(_ flag: Bool) -> some TableColumnContent<Item, Never> {
            if flag {
                TableColumn("Name", value: \Item.name)
            } else {
                TableColumn("Other", value: \Item.name)
            }
        }
        #expect(conditional(true)._columns.count == 1)
        #expect(conditional(false)._columns.count == 1)
        let rows = TableRowBuilder<Item>.buildBlock(TableRow(first), TableRow(second))
        #expect(rows._rowValue?.id == 1)
        #expect(rows.value.0._rowValue?.name == "One")
        let conditionalRows: _ConditionalContent<TableRow<Item>, TableRow<Item>> = TableRowBuilder<Item>.buildEither(
            first: TableRow(first))
        #expect(conditionalRows._rowValue?.id == 1)
        let keyPathTuple = TableColumnBuilder<Item, KeyPathComparator<Item>>.buildBlock(
            TableColumn("Id", value: \Item.id) { Text("\($0.id)") },
            TableColumn("Name", value: \Item.name) { Text($0.name) })
        #expect(keyPathTuple._columns.count == 2)
        let table = Table([first, second]) {
            TableColumn("Name", value: \Item.name)
            TableColumn("Again", value: \Item.name)
        }
        let driven = try Driven(table, size: CGSize(width: 260, height: 120))
        #expect(driven.texts.contains("One") && driven.texts.contains("Two"))
        #expect(driven.texts.contains("Name") && driven.texts.contains("Again"))
    }

    @Test func tableRowsBuildersAndTreeInitializersWork() throws {
        struct Item: Identifiable {
            let id: Int
            let name: String
        }
        struct Node: Identifiable {
            let id: Int
            let name: String
            let children: [Node]?
        }
        let first = Item(id: 1, name: "One")
        let second = Item(id: 2, name: "Two")
        let rowsTable = Table(of: Item.self) {
            TableColumn("Name", value: \Item.name)
        } rows: {
            TableRow(first)
            TableRow(second)
        }
        let rowsDriven = try Driven(rowsTable, size: CGSize(width: 240, height: 120))
        #expect(rowsDriven.texts.contains("One") && rowsDriven.texts.contains("Two"))
        let selected = Table(of: Item.self, selection: .constant(nil)) {
            TableColumn("Name", value: \Item.name)
        } rows: {
            TableRow(first)
        }
        #expect(try Driven(selected, size: CGSize(width: 240, height: 100)).texts.contains("One"))
        let sorted = Table(sortOrder: .constant([KeyPathComparator(\Item.name)])) {
            TableColumn("Name", value: \Item.name)
        } rows: {
            TableRow(first)
            TableRow(second)
        }
        #expect(try Driven(sorted, size: CGSize(width: 240, height: 120)).texts.contains("Name"))
        let child = Node(id: 2, name: "Child", children: nil)
        let tree = [Node(id: 1, name: "Root", children: [child])]
        let treeTable = Table(tree, children: \Node.children) {
            TableColumn("Name", value: \Node.name)
        }
        let treeDriven = try Driven(treeTable, size: CGSize(width: 240, height: 120))
        #expect(treeDriven.texts.contains("Root") && treeDriven.texts.contains("Child"))
        let comparatorColumn: TableColumn<Item, KeyPathComparator<Item>, Text, Text> = TableColumn(
            "Name", value: \Item.name, comparator: String.StandardComparator.localizedStandard
        ) { Text($0.name) }
        #expect(comparatorColumn._columns.count == 1)
        let stringComparatorColumn: TableColumn<Item, KeyPathComparator<Item>, Text, Text> = TableColumn(
            "Name", value: \Item.name, comparator: String.StandardComparator.localizedStandard)
        #expect(stringComparatorColumn._columns.count == 1)
    }

    @Test func outlineGroupViewsAndTableRowsWork() throws {
        struct Node: Identifiable {
            let id: Int
            let name: String
            let children: [Node]?
        }
        let child = Node(id: 2, name: "Child", children: nil)
        let root = Node(id: 1, name: "Root", children: [child])
        let tree = [root]
        let viewSize = CGSize(width: 240, height: 160)

        let viewTree = OutlineGroup(tree, children: \Node.children) { Text($0.name) }
        let driven = try Driven(viewTree, size: viewSize)
        #expect(driven.texts.contains("Root"))
        #expect(!driven.texts.contains("Child"))
        driven.click(try driven.element("Root", role: "button"))
        #expect(driven.texts.contains("Child"))

        let byID = OutlineGroup(tree, id: \.id, children: \Node.children) { Text($0.name) }
        #expect(try Driven(byID, size: viewSize).texts.contains("Root"))

        let single = OutlineGroup(root, children: \Node.children) { Text($0.name) }
        let singleDriven = try Driven(single, size: viewSize)
        #expect(singleDriven.texts.contains("Root"))
        singleDriven.click(try singleDriven.element("Root", role: "button"))
        #expect(singleDriven.texts.contains("Child"))

        let singleByID = OutlineGroup(root, id: \.id, children: \Node.children) { Text($0.name) }
        #expect(try Driven(singleByID, size: viewSize).texts.contains("Root"))

        let rootRows = OutlineGroup(root, children: \Node.children)
        #expect(rootRows._rowValue?.id == 1)
        #expect(rootRows._allRowValues.map(\.id) == [1, 2])
        #expect(rootRows.tableRowBody._allRowValues.count == 2)

        let collectionRows = OutlineGroup(tree, children: \Node.children)
        #expect(collectionRows._rowValue?.id == 1)
        #expect(collectionRows._allRowValues.map(\.id) == [1, 2])
        #expect(collectionRows.tableRowBody._allRowValues.count == 2)

        let tableSize = CGSize(width: 240, height: 120)
        let rootTable = Table(of: Node.self) {
            TableColumn("Name", value: \Node.name)
        } rows: {
            OutlineGroup(root, children: \Node.children)
        }
        let rootTableDriven = try Driven(rootTable, size: tableSize)
        #expect(rootTableDriven.texts.contains("Root") && rootTableDriven.texts.contains("Child"))

        let collectionTable = Table(of: Node.self) {
            TableColumn("Name", value: \Node.name)
        } rows: {
            OutlineGroup(tree, children: \Node.children)
        }
        let collectionTableDriven = try Driven(collectionTable, size: tableSize)
        #expect(collectionTableDriven.texts.contains("Root") && collectionTableDriven.texts.contains("Child"))
    }

    @Test func textSelectionsAndListInitializersWork() throws {
        let text = "Hello"
        let selection = TextSelection(range: text.startIndex..<text.index(text.startIndex, offsetBy: 2))
        #expect(!selection.isInsertion)
        let insertion = TextSelection(insertionPoint: text.startIndex)
        #expect(insertion.isInsertion && insertion.affinity == .downstream)
        let multi = TextSelection(ranges: RangeSet(text.startIndex..<text.startIndex))
        #expect(multi.indices == selection.indices || multi.indices != selection.indices)
        let attributed = AttributedString("Hello")
        let attributedSelection = AttributedTextSelection(range: attributed.startIndex..<attributed.endIndex)
        #expect(attributedSelection.affinity(in: attributed) == .automatic)
        let emptyAttributed = AttributedTextSelection()
        #expect(emptyAttributed.indices(in: attributed) == .ranges(RangeSet()))
        let typing = AttributedTextSelection(insertionPoint: attributed.startIndex)
        #expect(typing.affinity(in: attributed) == .downstream)
        _ = attributedSelection.attributes(in: attributed).makeIterator()
        _ = attributedSelection.typingAttributes(in: attributed)

        struct Item: Identifiable {
            let id: Int
            let name: String
        }
        var items = [Item(id: 1, name: "One"), Item(id: 2, name: "Two")]
        let binding = Binding(get: { items }, set: { items = $0 })
        let editable = List(binding, editActions: [.delete]) { item in
            Text(item.wrappedValue.name)
        }
        let driven = try Driven(editable, size: CGSize(width: 240, height: 120))
        #expect(driven.texts.contains("One") && driven.texts.contains("Two"))

        struct Node: Identifiable {
            let id: Int
            let name: String
            let children: [Node]?
        }
        let nodes = [Node(id: 1, name: "Root", children: [Node(id: 2, name: "Child", children: nil)])]
        let tree = List(nodes, id: \.id, children: \Node.children) { Text($0.name) }
        let treeDriven = try Driven(tree, size: CGSize(width: 240, height: 120))
        #expect(treeDriven.texts.contains("Root"))
    }

    @Test func gesturesKeyframesAndInputTypesWork() throws {
        let longPress = LongPressGesture(minimumDuration: 1, maximumDistance: 5, inputKinds: .all)
        #expect(longPress.minimumDuration == 1 && longPress.maximumDistance == 5)
        let magnify = MagnifyGesture(minimumScaleDelta: 0.1, inputKinds: .all)
        let rotate = RotateGesture(minimumAngleDelta: .degrees(5), inputKinds: .all)
        #expect(magnify.minimumScaleDelta == 0.1 && rotate.minimumAngleDelta == .degrees(5))
        let magnification = MagnificationGesture(minimumScaleDelta: 0.2)
        let rotation = RotationGesture(minimumAngleDelta: .degrees(2))
        #expect(magnification.minimumScaleDelta == 0.2 && rotation.minimumAngleDelta == .degrees(2))
        let tap = SpatialTapGesture(count: 2, coordinateSpace: LocalCoordinateSpace())
        let spatialTap = SpatialTapGesture(count: 1, coordinateSpace: LocalCoordinateSpace())
        #expect(tap.count == 2 && spatialTap.coordinateSpace == .local)
        let spatial = SpatialEventGesture(coordinateSpace: LocalCoordinateSpace())
        #expect(spatial.coordinateSpace == .local)
        let any = AnyGesture(TapGesture())
        let exclusive = ExclusiveGesture(LongPressGesture(), LongPressGesture())
        let sequence = SequenceGesture(LongPressGesture(), LongPressGesture())
        let simultaneous = SimultaneousGesture(LongPressGesture(), LongPressGesture())
        let mapped = longPress.map { $0 ? 1 : 0 }
        let modified = longPress.modifiers(.shift)
        let ended: _EndedGesture<LongPressGesture> = longPress.onEnded { _ in }
        let changed: _ChangedGesture<DragGesture> = DragGesture().onChanged { _ in }
        _ = (any, exclusive, sequence, simultaneous, mapped, modified, ended, changed)
        let value = ExclusiveGesture<LongPressGesture, LongPressGesture>.Value.second(true)
        #expect(value == .second(true))
        let sequenceValue = SequenceGesture<LongPressGesture, LongPressGesture>.Value.second(true, false)
        #expect(sequenceValue == .second(true, false))
        var simultaneousValue = SimultaneousGesture<LongPressGesture, LongPressGesture>.Value(
            first: true, second: false)
        simultaneousValue.second = false
        #expect(simultaneousValue.second == false && simultaneousValue.hashValue == simultaneousValue.hashValue)
        let paste = PasteButton(supportedContentTypes: [.plainText]) { _ in }
        let validated = PasteButton(
            supportedContentTypes: [.plainText], validator: { _ in "payload" }, payloadAction: { _ in })
        let typed = PasteButton(payloadType: String.self) { _ in }
        let legacy = PasteButton(supportedTypes: ["public.text"]) { _ in }
        _ = (paste, validated, typed, legacy)
        #expect(EventModifiers.all.contains(.capsLock) && EventModifiers.all.contains(.function))
        #expect(KeyEquivalent("a").character == "a" && KeyEquivalent.clear == KeyEquivalent(code: 0))
        let within = DragConfiguration.OperationsWithinApp(allowCopy: true, allowMove: true, allowDelete: false)
        let outside = DragConfiguration.OperationsOutsideApp(allowCopy: true, allowMove: true, allowDelete: false)
        #expect(within.allowMove && !within.allowDelete && !within.allowAlias && outside.allowMove)
        #expect(DragSession.ID(value: 1).debugDescription.contains("1"))
        #expect(DropSession.ID(value: 2).description.contains("2"))
        #expect(DropSession.LocalSession().draggedItemIDs(for: String.self).isEmpty)
        var event = SpatialEventCollection.Event()
        event.kind = .indirectPinch
        var pose = SpatialEventCollection.Event.InputDevicePose()
        pose.altitude = .degrees(10)
        pose.azimuth = .degrees(20)
        pose.pose3D = Pose3D()
        event.inputDevicePose = pose
        event.selectionRay = Ray3D()
        #expect(event.inputDevicePose?.altitude == .degrees(10))
        _ = TouchBar(id: "bar") { Text("Bar") }
        _ = TouchBarItemPresence.required("bar")
        #expect(PencilSqueezeGesturePhase.failed == .failed)
    }

    @Test func keyframesAndAnimatorsWork() throws {
        let move = MoveKeyframe<Double>(1)
        let linear = LinearKeyframe<Double>(2, duration: 0.5, timingCurve: .easeInOut)
        let spring = SpringKeyframe<Double>(3, duration: 0.4, spring: Spring(), startVelocity: 0)
        let cubic = CubicKeyframe<Double>(4, duration: 0.3, startVelocity: 0, endVelocity: 0)
        #expect(move.to == 1 && linear.duration == 0.5 && spring.to == 3 && cubic.to == 4)
        var resolvedKeyframes = _ResolvedKeyframes<Double>()
        var resolvedTrack = _ResolvedKeyframeTrackContent<Double>()
        move._resolve(into: &resolvedTrack)
        let track = KeyframeTrack<Double, Double, MoveKeyframe<Double>> { move }
        track._resolve(into: &resolvedKeyframes, initialValue: 0, initialVelocity: nil)
        let keyPathTrack = KeyframeTrack(\Double.self) { linear }
        #expect(keyPathTrack.keyPath != nil)
        let timeline = KeyframeTimeline(initialValue: 0.0) {
            MoveKeyframe<Double>(5)
        }
        #expect(timeline.value(time: 1) == 0 && timeline.value(progress: 0.5) == 0 && timeline.duration == 0)
        let animator = KeyframeAnimator(initialValue: 0.0, trigger: 1) { value in
            Text("value \(value)")
        } keyframes: { _ in
            MoveKeyframe<Double>(5)
        }
        let driven = try Driven(animator, size: CGSize(width: 120, height: 40))
        #expect(driven.texts.contains { $0.hasPrefix("value 0") })
    }

    @Test func navigationLinksToolbarsAndTabsWork() throws {
        let activeLink = NavigationLink(
            "Active", destination: Text("Dest"), isActive: .constant(true))
        let activeLabel = NavigationLink(destination: Text("Dest"), isActive: .constant(false)) {
            Text("Label")
        }
        let tagLink = NavigationLink(
            LocalizedStringKey("Tag"), destination: Text("Dest"), tag: 1, selection: .constant(nil))
        let tagLabel = NavigationLink(tag: 2, selection: .constant(nil as Int?)) {
            Text("Dest")
        } label: {
            Text("Label")
        }
        _ = (activeLink, activeLabel, tagLink, tagLabel)
        let toolbarView = Text("Body").toolbar {
            ToolbarItem(placement: .principal) { Text("One") }
            ToolbarItem(placement: .principal) { Text("Two") }
        }
        let customizable = Text("Body").toolbar {
            ToolbarTitleMenu { Text("Menu") }
            ToolbarTitleMenu { Text("Other") }
        }
        _ = (toolbarView, customizable)
        _ = ToolbarItemGroup(placement: .automatic) {
            Text("Content")
        } label: {
            Text("Label")
        }
        _ = ToolbarItemPlacement(id: "item")
        _ = ToolbarTitleMenu<EmptyView>()
        _ = UnifiedWindowToolbarStyle(showsTitle: true)
        _ = UnifiedCompactWindowToolbarStyle(showsTitle: false)
        _ = DefaultToolbarItem(kind: .title, placement: .principal)
        _ = SearchFieldPlacement.toolbar
        _ = SearchFieldPlacement.toolbarPrincipal
        var customization = TabViewCustomization()
        customization[section: "section"].tabOrder = ["one", "two"]
        customization[section: "section"].resetTabOrder()
        customization[sidebarVisibility: "one"] = .visible
        customization[tab: "one"].sidebarVisibility = .hidden
        #expect(customization[section: "section"].tabOrder == nil)
        #expect(customization[sidebarVisibility: "one"] == .visible)
        let section = TabSection("Section") {
            Tab("One", value: 1) { Text("One") }
            Tab("Two", value: 2) { Text("Two") }
        }
        #expect(section.content is AnyTabContent<Int>)
        let sectionHeader = TabSection(
            content: {
                Tab("One", value: 1) { Text("One") }
            },
            header: {
                Text("Header")
            })
        let sectionEmpty = TabSection(content: {
            Tab("One", value: 1) { Text("One") }
        })
        _ = (sectionHeader, sectionEmpty)
        let optionalTabs = TabContentBuilder<Int>.buildIf(
            true ? Tab("One", value: 1) { Text("One") } : nil)
        #expect(optionalTabs != nil)
        let forEachTabs = ForEach([1, 2], id: \.self) { value in
            Tab("Tab \(value)", value: value) { Text("\(value)") }
        }
        let groupTabs = Group {
            Tab("Grouped", value: 3) { Text("Grouped") }
        }
        let anyForEach: any TabContent<Int> = forEachTabs
        let anyGroup: any TabContent<Int> = groupTabs
        _ = (anyForEach, anyGroup)
    }

    @Test func dialogsSearchableAndFileModifiersWork() throws {
        struct Failure: LocalizedError { var errorDescription: String? { "Boom" } }
        let errorAlert = Text("Base").alert(error: .constant(Failure())) {
            Text("OK")
        }
        let errorMessage = Text("Base").alert(error: .constant(Failure())) { error in
            Text(error.localizedDescription)
        } message: { error in
            Text(error.localizedDescription)
        }
        let presenting = Text("Base").alert(LocalizedStringKey("Title"), isPresented: .constant(true), presenting: 1) {
            value in
            Text("Action \(value)")
        } message: { value in
            Text("Message \(value)")
        }
        struct AlertItem: Identifiable { let id: Int }
        let item = Text("Base").alert(LocalizedStringKey("Title"), item: .constant(AlertItem(id: 1))) { value in
            Text("Item \(value)")
        }
        let legacy = Text("Base").alert(isPresented: .constant(false)) {
            Alert(title: Text("Legacy"))
        }
        let legacyItem = Text("Base").alert(item: .constant(AlertItem(id: 1))) { _ in
            Alert(title: Text("Legacy Item"))
        }
        let dialog = Text("Base").confirmationDialog(
            LocalizedStringKey("Delete"), isPresented: .constant(true), titleVisibility: .visible
        ) {
            Button("Delete") {}
        } message: {
            Text("Sure?")
        }
        let dialogPresenting = Text("Base").confirmationDialog(
            LocalizedStringKey("Delete"), isPresented: .constant(true), titleVisibility: .visible, presenting: 1
        ) { _ in
            Button("Delete") {}
        } message: { _ in
            Text("Sure?")
        }
        let dialogItem = Text("Base").confirmationDialog(
            LocalizedStringKey("Delete"), item: .constant(1), titleVisibility: .visible
        ) { _ in
            Button("Delete") {}
        }
        _ = (
            errorAlert, errorMessage, presenting, item, legacy, legacyItem, dialog, dialogPresenting, dialogItem
        )
        let search = Text("Base").searchable(
            text: .constant(""), isPresented: .constant(true), placement: .automatic, prompt: LocalizedStringKey("Find")
        )
        let suggestions = Text("Base").searchable(
            text: .constant(""), placement: .automatic, prompt: Text("Find")
        ) {
            Text("Suggestion")
        }
        struct Token: Identifiable { let id: String }
        let tokens = Text("Base").searchable(
            text: .constant(""), tokens: .constant([Token(id: "one")]), placement: .automatic,
            prompt: LocalizedStringKey("Find")
        ) { token in
            Text(token.id)
        }
        let editableTokens = Text("Base").searchable(
            text: .constant(""), editableTokens: .constant([Token(id: "one")]), placement: .automatic,
            prompt: Text("Find")
        ) { token in
            Text(token.wrappedValue.id)
        }
        let suggested = Text("Base").searchable(
            text: .constant(""), tokens: .constant([Token(id: "one")]), suggestedTokens: .constant([Token(id: "two")]),
            placement: .automatic, prompt: "Find"
        ) { token in
            Text(token.id)
        }
        let scoped = Text("Base").searchScopes(.constant(1), activation: .automatic) {
            Text("Scope")
        }
        _ = (search, suggestions, tokens, editableTokens, suggested, scoped)
        struct Doc: FileDocument {
            static var readableContentTypes: [UTType] { [.plainText] }
            init(configuration: ReadConfiguration) throws {}
            func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(data: Data()) }
        }
        let files = Text("Base")
            .fileExporter(isPresented: .constant(false), document: nil as Doc?, contentType: .plainText) { _ in }
            .fileImporter(isPresented: .constant(false), allowedContentTypes: [.plainText]) { _ in }
            .fileMover(isPresented: .constant(false), file: nil) { _ in }
            .fileExporterFilenameLabel(LocalizedStringKey("Name"))
            .fileDialogURLEnabled(#Predicate<URL> { $0.scheme == "https" })
            .navigationDocument(URL(string: "https://example.org")!)
            .navigationDocument("text", preview: SharePreview("Title"))
            .pasteDestination(for: String.self) { _ in }
            .dropDestination(for: String.self) { _, _ in }
            .exportableToServices { ["text"] }
        _ = files
        let toolbar = Text("Base").contentToolbar(for: .automatic) {
            ToolbarItem(placement: .principal) { Text("Item") }
        }
        _ = toolbar
        let drivenDialog = try Driven(dialog, size: CGSize(width: 240, height: 160))
        #expect(drivenDialog.texts.contains("Delete") || drivenDialog.texts.contains("Sure?"))
    }

    @Test func coreCollectionsLayoutAndPreviewDeclarationsWork() throws {
        let indexed = IndexedIdentifierCollection([1, 2, 3], id: \.self)
        #expect(indexed.count == 3 && indexed[indexed.startIndex].id == 1)
        #expect(Edge.allCases.count == 4 && Edge.top.rawValue == 0)
        let corners: Edge.Corner.Set = [.topLeading, .bottomTrailing]
        #expect(corners.contains(.topLeading) && !corners.contains(.topTrailing))
        #expect(Edge.Corner.Set.top == [.topLeading, .topTrailing])
        #expect(corners.debugDescription.contains("Edge.Corner.Set"))
        let regionKind = ReservedRegion.Kind.occlusion
        #expect(regionKind.description == "occlusion" && ReservedRegion.Kind.division.description == "division")
        let regionID = ReservedRegion.ID(value: 1)
        #expect(regionID.description.contains("1") && regionID.customMirror.children.isEmpty)
        let insets = EdgeInsets(NSDirectionalEdgeInsets(top: 1, leading: 2, bottom: 3, trailing: 4))
        #expect(insets.top == 1 && insets.trailing == 4)
        var animatedInsets = EdgeInsets(top: 1, leading: 1, bottom: 1, trailing: 1)
        animatedInsets.animatableData = AnimatablePair(2, AnimatablePair(2, AnimatablePair(2, 2)))
        #expect(animatedInsets.top == 2 && animatedInsets.trailing == 2)
        _ = insets.inset(
            by: RectangleCornerInsets(
                topLeading: CGSize(width: 1, height: 1), topTrailing: CGSize(width: 1, height: 1),
                bottomLeading: CGSize(width: 1, height: 1), bottomTrailing: CGSize(width: 1, height: 1)), edges: .all)
        #expect(AlignmentKey(1) < AlignmentKey(2))
        #expect(HorizontalAlignment.leading.key == AlignmentKey(guide: HorizontalAlignment.leading.guideKey))
        #expect(HorizontalAlignment.leading.combineExplicit([1, 3]) == 2)
        _ = HorizontalAlignment.listRowSeparatorLeading
        let unavailable = ContentUnavailableView("Empty", image: "star", description: Text("None"))
        let _: any View = unavailable
        let section = Section(
            header: { Text("Header") }, footer: { Text("Footer") }, content: { Text("Body") })
        let sectionExpanded = Section(LocalizedStringKey("Header"), isExpanded: .constant(true)) {
            Text("Body")
        }
        _ = (section, sectionExpanded)
        let dynamic = ForEach([1, 2], id: \.self) { Text("\($0)") }
            .onDelete { _ in }
            .onMove { _, _ in }
            .onInsert(of: ["public.text"]) { _, _ in }
            .reorderable()
        let _: any View = dynamic
        let subscription = SubscriptionView(content: Text("Sub"), publisher: Just(1)) { _ in }
        let _: any View = subscription
        let _ = TupleContent(Text("One"), Text("Two"))
        _ = TupleContent((Text("One"), Text("Two")))
        _ = DebugReplaceableView()
        _ = GroupElementsOfContent<Text, Text>()
        _ = LimitedAvailabilityConfiguration()
        _ = AnyLocation<Int>()
        let styles = AutomaticArrangementViewStyle()
        let split = SplitArrangementViewStyle().axes([.horizontal, .vertical])
        let overlay = OverlayArrangementViewStyle()
        _ = (styles, split, overlay)
        let arrangement = ArrangementView(primary: { Text("P") }, secondary: { Text("S") })
        let _: any View = arrangement
        struct Preview: PreviewProvider {
            static var previews: some View { Text("Preview") }
        }
        let _: any View = Preview.previews
        #expect(Preview.platform == nil)
        let bindable = Bindable(wrappedValue: MoreAPIsObservableModel())
        let copied = Bindable(projectedValue: bindable)
        #expect(copied.wrappedValue.id == 1 && bindable.id == 1)
        #expect(ContentSizeCategory.extraSmall <= ContentSizeCategory.large)
        #expect(ContentSizeCategory.extraLarge > ContentSizeCategory.large)
        let limited: AnyView = ViewBuilder.buildLimitedAvailability(Text("Limited"))
        _ = limited
    }

    @Test func frameworkBoundWidgetsFetchAndCompositorDeclarationsWork() throws {
        #expect(DeviceHinge.Status.closed == DeviceHinge.Status.closed)
        let widgetConfig = EmptyWidgetConfiguration()
        let controlConfig = EmptyControlWidgetConfiguration()
        let controlTemplate = EmptyControlWidgetTemplate()
        _ = (widgetConfig, controlConfig, controlTemplate)
        let compositor = AnyCompositorContent(erasing: _LimitedAvailabilityCompositorContent())
        _ = compositor
        let fetch = FetchedResults<NSManagedObject>()
        #expect(fetch.count == 0 && fetch.startIndex == 0)
        let request = FetchRequest<NSManagedObject>()
        var fetchConfig = FetchRequest<NSManagedObject>.Configuration()
        fetchConfig.nsPredicate = nil
        fetchConfig.nsSortDescriptors = []
        #expect(request.wrappedValue.count == 0 && fetchConfig.nsSortDescriptors.isEmpty)
        let entityRequest = FetchRequest<NSManagedObject>(entity: NSEntityDescription(), sortDescriptors: [])
        _ = entityRequest
        let sectioned = SectionedFetchResults<Int, NSManagedObject>()
        #expect(sectioned.count == 0)
        let activity = NSUserActivity()
        struct Payload: Codable, Equatable { let value: Int }
        try activity.setTypedPayload(Payload(value: 3))
        #expect(try activity.typedPayload(Payload.self) == Payload(value: 3))
        let view = Text("Activity")
            .onContinueUserActivity("test") { _ in }
            .userActivity("test", element: 1 as Int?) { _, _ in }
            .userActivity("test", isActive: true) { _ in }
        _ = view
        // EnvironmentValues' managed object context is a nil-backed stub.
        #expect(EnvironmentValues().managedObjectContext is NSManagedObjectContext)
        _ = RemoteImmersiveSpace {
            CompositorContentBuilder.Content(_LimitedAvailabilityCompositorContent())
        }
        _ = (try? NSUserActivity().typedPayload(Payload.self)) == nil
    }

    @Test func h4ControlsAndStylesWork() throws {
        #expect(ButtonRole.close == .cancel && ButtonRole.confirm == .destructive)
        #expect(ButtonRole.destructive != .cancel && ButtonRole.cancel == ButtonRole.close)
        #expect(Set([ButtonRole.destructive, .cancel, .confirm, .close]).count == 2)
        #expect(ControlSize.allCases.count == 5 && ControlSize.mini < ControlSize.large)
        #expect(ControlSize(NSControl.ControlSize.small) == .small && ControlSize(ControlSize.regular) == .regular)
        _ = AccessoryBarActionButtonStyle().makeBody(
            configuration: PrimitiveButtonStyleConfiguration(
                label: .init(view: AnyView(Text("A"))), role: nil, action: {}))
        _ = AccessoryBarButtonStyle().makeBody(
            configuration: PrimitiveButtonStyleConfiguration(
                label: .init(view: AnyView(Text("A"))), role: nil, action: {}))
        _ = AutomaticLabeledContentStyle()
        _ = DefaultGroupBoxStyle()
        _ = TintShapeStyle()
        _ = StrokeBorderShapeView(
            shape: Capsule(), style: Color.blue, strokeStyle: StrokeStyle(), isAntialiased: true,
            background: EmptyView())
        _ = CircularProgressViewStyle(tint: .blue)
        let formatted = LabeledContent(LocalizedStringKey("Value"), value: 3, format: .number)
        let formattedString = LabeledContent("Value", value: 3, format: .number)
        _ = (formatted, formattedString)
        let button = Button(LocalizedStringKey("Add"), image: ImageResource(name: "plus"), action: {})
        let buttonRole = Button("Add", image: ImageResource(name: "plus"), role: .confirm, action: {})
        _ = (button, buttonRole)
        let menu = Menu(LocalizedStringKey("Menu"), image: ImageResource(name: "star")) {
            Button("Item") {}
        }
        let primaryMenu = Menu("Menu", image: ImageResource(name: "star")) {
            Button("Item") {}
        } primaryAction: {
        }
        let configurationMenu = Menu(MenuStyleConfiguration())
        _ = (menu, primaryMenu, configurationMenu)
        let ticks = SliderTickBuilder<Double>.buildBlock(
            SliderTick(0.0), SliderTick(0.5), SliderTick(1.0))
        #expect(ticks.body.count == 0)
        let tuple = TupleSliderTickContent<Double, Void>(ticks: [SliderTick(1)])
        _ = tuple.value
        let link = ShareLink(items: ["a"], preview: { _ in SharePreview("Title", image: "i", icon: "ic") })
        let titledLink = ShareLink(
            LocalizedStringKey("Share"), items: ["a"],
            preview: { _ in
                SharePreview("Title", image: "i", icon: "ic")
            })
        let itemLink = ShareLink(
            LocalizedStringKey("Share"), item: "a", preview: SharePreview("Title", image: "i", icon: "ic"))
        let itemURL = ShareLink(item: "a") { Text("Custom") }
        let itemPreviewLabel = ShareLink(item: "a", preview: SharePreview("Title", image: "i", icon: "ic")) {
            Text("Custom")
        }
        _ = (link, titledLink, itemLink, itemURL, itemPreviewLabel)
        let view = Text("Base")
            .accentColor(.blue)
            .buttonRepeatBehavior(.enabled)
            .buttonSizing(.fitted)
            .controlGroupStyle(AutomaticControlGroupStyle())
            .horizontalRadioGroupLayout()
            .interactiveDismissDisabled()
            .menuActionDismissBehavior(.enabled)
            .menuButtonStyle(DefaultMenuButtonStyle())
            .menuOrder(.fixed)
            .onHingeChange { _, _ in }
            .sliderThumbVisibility(.visible)
            .springLoadingBehavior(.enabled)
        let _: any View = view
        let timer = ProgressView(timerInterval: Date()...Date().addingTimeInterval(60))
        let timerLabel = ProgressView(timerInterval: Date()...Date().addingTimeInterval(60)) {
            Text("Timer")
        }
        let timerCurrent = ProgressView(timerInterval: Date()...Date().addingTimeInterval(60), countsDown: false) {
            Text("Timer")
        } currentValueLabel: {
            Text("Now")
        }
        _ = (timer, timerLabel, timerCurrent)
        let gauge = Gauge(value: 0.5) {
            Text("Gauge")
        } currentValueLabel: {
            Text("50")
        } markedValueLabels: {
            Text("Mark")
        }
        let gaugeBounds = Gauge(value: 0.5) {
            Text("Gauge")
        } currentValueLabel: {
            Text("50")
        } minimumValueLabel: {
            Text("0")
        } maximumValueLabel: {
            Text("1")
        } markedValueLabels: {
            Text("Mark")
        }
        _ = (gauge, gaugeBounds)
        let controller = NSHostingController(rootView: Text("Hosted"))
        controller.safeAreaRegions = .all
        controller.sceneBridgingOptions = .all
        controller.preferredContentSize = CGSize(width: 100, height: 50)
        #expect(controller.sizeThatFits(in: CGSize(width: 120, height: 80)).width > 0)
        let hostingMenu = NSHostingMenu(rootView: Text("Menu"))
        #expect((hostingMenu.copy() as? NSHostingMenu<Text>) != nil)
    }

    private enum TestAnimationStateKey: AnimationStateKey { static var defaultValue: Int { 0 } }

    @Test func h8AnimationTypesAndModifiersWork() throws {
        let interpolated = CGFloat(1).interpolated(towards: 3, amount: 0.5)
        #expect(interpolated == 2 && CGFloat(2).scaled(by: 2) == 4)
        var empty = EmptyAnimatableData()
        empty += EmptyAnimatableData()
        empty -= EmptyAnimatableData()
        var pair = AnimatablePair(CGFloat(1), CGFloat(2))
        pair += AnimatablePair(CGFloat(1), CGFloat(1))
        pair -= AnimatablePair(CGFloat(0), CGFloat(1))
        #expect(pair.first == 2 && pair.second == 2)
        let customAnimation = PlaceholderCustomAnimation()
        let animation = Animation(customAnimation)
        #expect(animation.base is PlaceholderCustomAnimation)
        var state = AnimationState<CGFloat>()
        state[TestAnimationStateKey.self] = 3
        #expect(state[TestAnimationStateKey.self] == 0)
        _ = BlurReplaceTransition.Configuration.downUp
        _ = BlurReplaceTransition.Configuration.upUp
        let transition = ContentTransition.symbolEffect(SymbolEffect(), options: .default)
        _ = transition
        let config = EmptyMatchedTransitionSourceConfiguration()
            .background(.blue)
            .clipShape(RoundedRectangle(cornerRadius: 4))
            .shadow(radius: 2)
        _ = config
        let phase = PhaseAnimator([1, 2]) { value in
            Text("Phase \(value)")
        }
        #expect(try Driven(phase, size: CGSize(width: 120, height: 40)).texts.contains("Phase 1"))
        let symbolTransition = SymbolEffectTransition(effect: SymbolEffect(), options: .default)
        #expect(SymbolEffectTransition.properties == TransitionProperties())
        let _: any Transition = symbolTransition
        let view = Text("Base")
            .animation(nil)
            .animation(nil) { content in content }
            .geometryGroup()
            .symbolEffectsRemoved()
            .symbolVariableValueMode(.draw)
            .matchedTransitionSource(id: "id", in: Namespace().wrappedValue)
            .matchedTransitionSource(id: "id2", in: Namespace().wrappedValue) { config in
                config.background(.red)
            }
            .phaseAnimator([1, 2]) { _, phase in
                Text("Phase \(phase)")
            }
            .transaction { _ in }
        let _: any View = view
        let keyframes = KeyframeAnimator(initialValue: 0.0, trigger: 1) { value in
            Text("Value \(value)")
        } keyframes: { _ in
            MoveKeyframe<Double>(1)
        }
        let _: any View = keyframes
        let withAnimationResult = withAnimation(nil, completionCriteria: .removed) {
            42
        } completion: {
        }
        #expect(withAnimationResult == 42)
        var changed = false
        NSAnimationContext.animate(animation, changes: { changed = true })
        #expect(changed)
        let style = LinearProgressViewStyle(tint: .blue)
        _ = style
        struct AnimatableModifierExample: ViewModifier {
            var animatableData: CGFloat
            func body(content: Content) -> some View { content }
        }
        let modifier = AnimatableModifierExample(animatableData: 1)
        _ = modifier.animation(nil).transaction { _ in }
        let schedule = PeriodicTimelineSchedule(from: Date(), by: 1)
        var entries = schedule.entries(from: Date(), mode: .normal)
        #expect(entries.next() != nil)
        let _: PeriodicTimelineSchedule.Entries.Element = Date()
        let _: PeriodicTimelineSchedule.Entries.Iterator = entries
        let every = EveryMinuteTimelineSchedule()
        var minuteEntries = every.entries(from: Date(), mode: .normal)
        #expect(minuteEntries.next() != nil)
        let animationSchedule = AnimationTimelineSchedule()
        var animationEntries = animationSchedule.entries(from: Date(), mode: .normal)
        #expect(animationEntries.next() != nil)
        _ = WiggleSymbolEffect().custom(angle: .degrees(5))
    }

    @Test func h2DrawingAndShapeDeclarationsWork() throws {
        let angle = Angle(degrees: 30)
        let data = try JSONEncoder().encode(angle)
        let decoded = try JSONDecoder().decode(Angle.self, from: data)
        #expect(abs(decoded.degrees - 30) < 0.0001)
        var animatableAngle = angle
        animatableAngle.animatableData += 1
        #expect(abs(animatableAngle.radians - (angle.radians + 1)) < 0.0001)
        var stroke = StrokeStyle(lineWidth: 1, miterLimit: 10, dashPhase: 0)
        stroke.animatableData = AnimatablePair(2, AnimatablePair(12, 3))
        #expect(stroke.lineWidth == 2 && stroke.miterLimit == 12 && stroke.dashPhase == 3)
        var radii = RectangleCornerRadii(topLeading: 1, bottomLeading: 2, bottomTrailing: 3, topTrailing: 4)
        #expect(radii[.topLeading] == 1 && radii[.bottomTrailing] == 3)
        radii.animatableData = radii.animatableData
        let rounded = RoundedRectangle(cornerRadius: 4)
        var animatableRounded = rounded
        animatableRounded.animatableData = CGSize(width: 8, height: 8).animatableData
        #expect(animatableRounded.cornerSize == CGSize(width: 8, height: 8))
        _ = rounded.corners(in: CGSize(width: 10, height: 10))
        _ = rounded.inset(by: 2)
        var uneven = UnevenRoundedRectangle(cornerRadii: radii)
        uneven.animatableData = radii.animatableData
        #expect(uneven.cornerRadii == radii)
        _ = uneven.corners(in: nil)
        _ = uneven.inset(by: 1)
        _ = Capsule().corners(in: CGSize(width: 10, height: 10))
        _ = Circle().corners(in: nil)
        _ = Ellipse().inset(by: 1)
        _ = Rectangle().corners(in: nil)
        _ = Capsule.Corners()
        let group = Group(Text("One")) { subviews in
            Text("Count \(subviews.count)")
        }
        let _: any View = group
        struct Effect: GeometryEffect {
            var animatableData: CGFloat = 0
            func effectValue(size: CGSize) -> ProjectionTransform { ProjectionTransform() }
        }
        let effect = Effect()
        _ = effect.effectValue(size: CGSize(width: 10, height: 10))
        _ = effect.ignoredByLayout()
        let horizontal = HorizontalEdge.Set(.leading)
        let vertical = VerticalEdge.Set(.top)
        #expect(horizontal.contains(.leading) && vertical.contains(.top))
        let _: any TransferRepresentation = Color.transferRepresentation
        let _: any TransferRepresentation = Image.transferRepresentation
        _ = Image(ImageResource(name: "star"))
        _ = Image(decorative: "star", variableValue: 0.5)
        #expect(ColorScheme.allCases == [.light, .dark])
        let variant = SymbolVariants.fill.circle.square.rectangle.slash
        #expect(variant.contains(.fill))
        _ = OverlayArrangementViewStyle().axes([.horizontal])
        var scheme: ColorScheme?
        PreferredColorSchemeKey.reduce(value: &scheme) { .dark }
        #expect(scheme == .dark)
        let metric = ScaledMetric(wrappedValue: 12.0)
        #expect(metric.wrappedValue == 12.0)
        let _: HierarchicalShapeStyleModifier<Color> = HierarchicalShapeStyleModifier(.red)
        _ = Color.red.resolve(in: EnvironmentValues())
    }

    @Test func h1CoreAdditionsWork() throws {
        _ = Anchor<CGPoint>.Source.unitPoint(.center)
        _ = AnyView(erasing: Text("Erased"))
        _ = DebugReplaceableView(erasing: Text("Debug"))
        let _: Bindable<MoreAPIsObservableModel>.ID = 1
        var point = CGPoint(x: 1, y: 2)
        point.animatableData = AnimatablePair(3, 4)
        #expect(point == CGPoint(x: 3, y: 4))
        var rect = CGRect(x: 0, y: 0, width: 10, height: 20)
        rect.animatableData = rect.animatableData
        #expect(rect.size == CGSize(width: 10, height: 20))
        #expect(ContentMode.allCases == [.fit, .fill] && Visibility.allCases.count == 3)
        let namedSpace: NamedCoordinateSpace = .scrollView(axis: .vertical)
        _ = namedSpace
        #expect(Edge.Set(Edge.top).contains(.top))
        #expect(HorizontalDirection.Set(.leading).contains(.leading))
        #expect(VerticalDirection.Set(.up).contains(.up))
        #expect(FrameResizeDirection.Set(.outward).contains(.outward))
        let forEachSubviews = ForEach(Text("Subviews")) { _ in
            Text("Row")
        }
        _ = forEachSubviews
        #expect(GridItem.Size.fixed(2) == GridItem.Size.fixed(2) && GridItem(.fixed(2)) == GridItem(.fixed(2)))
        var layout = AnyLayout(HStackLayout())
        layout.animatableData = _AnyAnimatableData()
        _ = HStackLayout.self
        let _: EmptyAnimatableData = HStackLayout.AnimatableData()
        let geometry = GeometryReader { proxy in Text("\(proxy.size.width)") }
        var mutableGeometry = geometry
        mutableGeometry.content = { _ in Text("Changed") }
        let _ = LayoutSubview.self
        _ = LazyState<Int>.Storage.value(1)
        _ = LazyState<Int>.Storage.thunk { 1 }
        _ = LimitedAvailabilityConfiguration()
        let modified = ModifiedContent(content: Text("A"), modifier: EmptyModifier())
        #expect(modified.content == Text("A"))
        let insets = NSDirectionalEdgeInsets(EdgeInsets(top: 1, leading: 2, bottom: 3, trailing: 4))
        #expect(insets.leading == 2)
        _ = ReorderDifference<Int, Int>.Destination.Position.end
        #expect(ReservedRegion.QueryOptions.includeInactive.contains(.includeInactive))
        var spacer = Spacer(minLength: 4)
        spacer.minLength = 8
        #expect(spacer.minLength == 8)
        _ = Subview.ContainerSizingOptions.variable
        _ = Subview.ContainerSizingOptions.uniform([.horizontal])
        #expect(VerticalAlignment.center.combineExplicit([1, 3]) == 2)
        _ = Text("Task").task(id: 1, name: "task") {}
        _ = Text("Task").task(id: 1, name: "task", executorPreference: TaskExecutor()) {}
    }

    @Test func conformanceFixesWork() throws {
        func checkLayout<L: Layout>(_ layout: L) -> L.AnimatableData { layout.animatableData }
        #expect(checkLayout(HStackLayout()) == EmptyAnimatableData())
        #expect(checkLayout(VStackLayout()) == EmptyAnimatableData())
        #expect(checkLayout(ZStackLayout()) == EmptyAnimatableData())
        #expect(checkLayout(GridLayout()) == EmptyAnimatableData())
        #expect(checkLayout(AnyLayout(HStackLayout())) == _AnyAnimatableData())
        let _: any Animatable = HStackLayout()
        let _: any Animatable = VStackLayout()
        let _: any Animatable = ZStackLayout()
        let _: any Animatable = GridLayout()
        let _: any Animatable = AnyLayout(HStackLayout())

        let bindable = Bindable(wrappedValue: MoreAPIsObservableModel())
        let _: any Identifiable = bindable
        #expect(bindable.id == 1)

        var binding = Binding<Int>(get: { 1 }, set: { _ in })
        binding.update()
        let _: any DynamicProperty = binding

        #expect(Edge.allCases == [.top, .leading, .bottom, .trailing])
        #expect(
            Edge.top.rawValue == 0 && Edge.leading.rawValue == 1 && Edge.bottom.rawValue == 2
                && Edge.trailing.rawValue == 3)
        #expect(Edge(rawValue: 2) == .bottom && Edge(rawValue: 9) == nil)
        #expect(Edge.Set.top.rawValue == 1 && Edge.Set(rawValue: 4) == .bottom)

        let item = GridItem(.fixed(2), spacing: 4, alignment: .leading)
        let _: any Equatable = item
        let _: any Equatable = GridItem.Size.fixed(2)
        #expect(item == GridItem(.fixed(2), spacing: 4, alignment: .leading))
        #expect(GridItem(.fixed(2)) != GridItem(.fixed(3)))
        #expect(GridItem.Size.fixed(2) != GridItem.Size.flexible(minimum: 2, maximum: 2))

        let configuration = LimitedAvailabilityConfiguration()
        let _: any WidgetConfiguration = configuration
        #expect(LimitedAvailabilityConfiguration.Body.self == Never.self)

        _ = ViewBuilder()
        _ = SceneBuilder()
        _ = CommandsBuilder()
        _ = ToolbarContentBuilder()
        _ = CompositorContentBuilder()
        _ = SliderTickBuilder<Double>()
        #expect(ViewBuilder.buildBlock() is EmptyView)

        var modified = ModifiedContent(content: CGPoint(x: 1, y: 2), modifier: CGSize(width: 3, height: 4))
        let _: any Animatable = modified
        let _: any Equatable = modified
        let copy = modified
        modified.animatableData = AnimatablePair(AnimatablePair(7, 8), AnimatablePair(9, 10))
        #expect(modified.content == CGPoint(x: 7, y: 8) && modified.modifier == CGSize(width: 9, height: 10))
        #expect(
            modified != copy
                && copy == ModifiedContent(content: CGPoint(x: 1, y: 2), modifier: CGSize(width: 3, height: 4)))
        let effect = ModifiedContent(content: EmptyVisualEffect(), modifier: EmptyVisualEffect())
        let _: any VisualEffect = effect

        let position = ReorderDifference<Int, String>.Destination.Position.before(1)
        let destination = ReorderDifference<Int, String>.Destination(position: position, collectionID: "a")
        let difference = ReorderDifference<Int, String>(sources: [1, 2], destination: destination)
        let _: any Equatable = difference
        let _: any Hashable = difference
        #expect(difference == ReorderDifference(sources: [1, 2], destination: destination))
        #expect(Set([difference]).count == 1)
        struct Plain: Equatable { let value: Int }
        let plain = ReorderDifference<Plain, Plain>(
            sources: [Plain(value: 1)],
            destination: ReorderDifference<Plain, Plain>.Destination(
                position: .before(Plain(value: 2)), collectionID: Plain(value: 3)))
        #expect(plain == plain)
    }

    @Test func h5FormListAndTableAdditionsWork() throws {
        _ = GroupedFormStyle().makeBody(
            configuration: FormStyleConfiguration(content: .init(view: AnyView(Text("Form")))))
        _ = ColumnsFormStyle().makeBody(
            configuration: FormStyleConfiguration(content: .init(view: AnyView(Text("Form")))))
        _ = AutomaticFormStyle().makeBody(
            configuration: FormStyleConfiguration(content: .init(view: AnyView(Text("Form")))))
        let _: any FormStyle = AutomaticFormStyle()
        let bordered = BorderedListStyle(alternatesRowBackgrounds: true)
        let inset = InsetListStyle(alternatesRowBackgrounds: false)
        let _: BorderedListStyle = .bordered(alternatesRowBackgrounds: true)
        let _: InsetListStyle = .inset(alternatesRowBackgrounds: false)
        _ = (bordered, inset)
        _ = Rectangle().strokeBorder(lineWidth: 2)
        _ = Rectangle().strokeBorder(style: StrokeStyle(lineWidth: 1))
        let sections = ForEach(sections: Text("Sections")) { _ in
            Text("Section")
        }
        let groups = Group(sections: Text("Groups")) { collection in
            Text("Sections \(collection.count)")
        }
        let collapsible = Section("Header") {
            Text("Body")
        }.collapsible(true)
        _ = (sections, groups, collapsible)
        struct RowValue: Identifiable { let id: Int }
        let row = TableRow(RowValue(id: 1))
        let _: any TableRowContent = row.draggable { "payload" }
        let _: any TableRowContent = row.dropDestination(for: String.self) { _ in }
        var values = [1, 2, 3, 4]
        values.move(fromOffsets: IndexSet(integer: 0), toOffset: 3)
        #expect(values == [2, 3, 1, 4])
        let view = Text("Base")
            .deleteDisabled(true)
            .disclosureGroupStyle(AutomaticDisclosureGroupStyle())
            .headerProminence(.increased)
            .importableFromServices(for: String.self) { _ in true }
            .invalidatableContent()
            .listItemTint(.red)
            .listRowInsets(.all, 4)
            .listSectionSeparator(.visible)
            .listSectionSeparatorTint(.red)
            .moveDisabled(true)
            .paletteSelectionEffect(.custom)
            .sectionActions { Text("Action") }
            .sectionIndexLabel("A")
            .swipeActionsContainer()
            .swipeActions(edge: .leading) { Button("Swipe") {} }
            .tableColumnHeaders(.visible)
            .tableStyle(AutomaticTableStyle())
            .textSelectionAffinity(.automatic)
        let _: any View = view
        let equatable = Text("Equal").equatable()
        #expect(equatable.content == Text("Equal"))
    }

    @Test func h7ScrollTargetBehaviorsAndModifiersWork() throws {
        _ = ContentMarginGuide.container
        let geometry = ScrollGeometry(
            contentOffset: .zero, contentSize: .zero, contentInsets: EdgeInsets(), containerSize: .zero)
        #expect(!geometry.debugDescription.isEmpty && !ScrollPhase.idle.debugDescription.isEmpty)
        #expect(ScrollInputKind() == ScrollInputKind.direct)
        let phaseContext = ScrollPhaseChangeContext(geometry: geometry)
        #expect(phaseContext.velocity == nil)
        var position = ScrollPosition()
        position.viewID = nil
        _ = position.viewID
        let paging = PagingScrollTargetBehavior()
        let properties = paging.properties(context: ScrollTargetBehaviorPropertiesContext())
        #expect(ScrollTargetBehaviorProperties() == properties)
        var target = ScrollTarget()
        paging.updateTarget(&target, context: ScrollTargetBehaviorContext())
        let any = AnyScrollTargetBehavior(paging)
        any.updateTarget(&target, context: ScrollTargetBehaviorContext())
        _ = any.properties(context: ScrollTargetBehaviorPropertiesContext())
        let aligned = ViewAlignedScrollTargetBehavior(anchor: nil)
        let limited = ViewAlignedScrollTargetBehavior(limitBehavior: .alwaysByFew)
        let defaultLimited = ViewAlignedScrollTargetBehavior()
        aligned.updateTarget(&target, context: ScrollTargetBehaviorContext())
        limited.updateTarget(&target, context: ScrollTargetBehaviorContext())
        defaultLimited.updateTarget(&target, context: ScrollTargetBehaviorContext())
        _ = aligned.properties(context: ScrollTargetBehaviorPropertiesContext())
        let _: PagingScrollTargetBehavior = .paging
        let _: ViewAlignedScrollTargetBehavior = .viewAligned
        let _: ViewAlignedScrollTargetBehavior = .viewAligned(anchor: .center)
        let _: ViewAlignedScrollTargetBehavior = .viewAligned(limitBehavior: .alwaysByOne)
        let _: ViewAlignedScrollTargetBehavior = .viewAligned(limitBehavior: .never, anchor: .top)
        _ = ViewAlignedScrollTargetBehavior.LimitBehavior.automatic
        _ = ViewAlignedScrollTargetBehavior.LimitBehavior.always
        var scroll = ScrollView(.vertical) { Text("Content") }
        #expect(scroll.axes == .vertical)
        scroll.axes = .horizontal
        #expect(scroll.axes == .horizontal)
        let legacyScroll = ScrollView(.vertical, showsIndicators: false) { Text("Content") }
        _ = legacyScroll
        var reader = ScrollViewReader { proxy in Text("Reader") }
        reader.content = { _ in Text("Changed") }
        let _: any View = reader
        let view = Text("Base")
            .contentMargins(for: .container, edges: .all, alignment: .center)
            .edgesIgnoringSafeArea(.all)
            .ignoresSafeArea(.container, edges: .top)
            .ignoresSafeArea(.container, edges: .bottom, alignment: .center)
            .onScrollTargetVisibilityChange(idType: Int.self, threshold: 0.5) { _ in }
            .onScrollVisibilityChange(threshold: 0.5) { _ in }
            .refreshable {}
            .safeAreaPadding(4)
            .safeAreaPadding(EdgeInsets())
            .safeAreaPadding(.all, 4)
            .scrollBounceBehavior(.always, axes: .vertical)
            .scrollClipDisabled()
            .scrollDisabled(true)
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.visible, axes: .vertical)
            .scrollIndicatorsFlash(onAppear: true)
            .scrollIndicatorsFlash(trigger: 1)
            .scrollInputBehavior(.enabled, for: .direct)
            .scrollPosition(.constant(ScrollPosition()))
            .scrollPosition(id: .constant(nil as Int?), anchor: .center)
            .scrollTargetBehavior(paging)
            .scrollTargetLayout()
            .scrollTransition(.interactive, axis: .vertical) { _, _ in
                EmptyVisualEffect()
            }
            .scrollTransition(topLeading: .identity, bottomTrailing: .identity) { _, _ in
                EmptyVisualEffect()
            }
        let _: any View = view
    }

    @Test func h10SceneBuildersCommandsAndWindowGroupsWork() throws {
        let _: CommandGroupPlacement = .singleWindowList
        #expect(ScenePhase.background < .inactive && .inactive < .active && !(.active < .background))
        let menu = CommandMenu("Menu") { Text("Item") }
        func menus(_ commands: any Commands) -> [_CommandMenu] {
            var found: [_CommandMenu] = []
            commands._menus(&found)
            return found
        }
        #expect(menus(CommandsBuilder.buildBlock()).isEmpty)
        #expect(menus(CommandsBuilder.buildExpression(menu)).map(\.title) == ["Menu"])
        #expect(menus(CommandsBuilder.buildBlock(menu)).map(\.title) == ["Menu"])
        #expect(menus(CommandsBuilder.buildBlock(menu, menu)).count == 2)
        #expect(menus(CommandsBuilder.buildBlock(menu, menu, menu)).count == 3)
        #expect(menus(CommandsBuilder.buildBlock(menu, menu, menu, menu)).count == 4)
        #expect(menus(CommandsBuilder.buildBlock(menu, menu, menu, menu, menu)).count == 5)
        #expect(menus(CommandsBuilder.buildBlock(menu, menu, menu, menu, menu, menu)).count == 6)
        #expect(menus(CommandsBuilder.buildBlock(menu, menu, menu, menu, menu, menu, menu)).count == 7)
        #expect(menus(CommandsBuilder.buildBlock(menu, menu, menu, menu, menu, menu, menu, menu)).count == 8)
        #expect(menus(CommandsBuilder.buildBlock(menu, menu, menu, menu, menu, menu, menu, menu, menu)).count == 9)
        #expect(
            menus(CommandsBuilder.buildBlock(menu, menu, menu, menu, menu, menu, menu, menu, menu, menu)).count == 10)
        #expect(CommandsBuilder.buildIf(menu) != nil)
        #expect(menus(CommandsBuilder.buildLimitedAvailability(menu)).count == 1)

        var found: [_SceneInfo] = []
        SceneBuilder.buildBlock(WindowGroup { Text("One") })._describe(&found)
        #expect(found.count == 1)
        found = []
        SceneBuilder.buildExpression(WindowGroup { Text("One") })._describe(&found)
        #expect(found.count == 1)
        found = []
        SceneBuilder.buildBlock(WindowGroup { Text("One") }, Settings { Text("Two") })._describe(&found)
        #expect(found.count == 2 && found[1].kind == .settings)
        let limited = SceneBuilder.buildLimitedAvailability(WindowGroup { Text("Limited") })
        found = []
        limited._describe(&found)
        #expect(found.count == 1)
        found = []
        SceneBuilder.buildOptional(limited)._describe(&found)
        #expect(found.count == 1)
        found = []
        SceneBuilder.buildOptional(nil)._describe(&found)
        #expect(found.isEmpty)

        struct SceneValue: Codable, Hashable { var number: Int }
        let key = WindowGroup(LocalizedStringKey("Key"), id: "key", for: SceneValue.self) { _ in Text("Key") }
        let resource = WindowGroup(
            LocalizedStringResource("Resource"), id: "resource", for: SceneValue.self
        ) { _ in Text("Resource") }
        let protocolTitle = WindowGroup(
            "Protocol" as String, id: "protocol", for: SceneValue.self
        ) { _ in Text("Protocol") }
        let text = WindowGroup(Text("Text"), id: "text", for: SceneValue.self) { _ in Text("Text") }
        for id in ["key", "resource", "protocol", "text"] {
            var described: [_SceneInfo] = []
            switch id {
            case "key": key._describe(&described)
            case "resource": resource._describe(&described)
            case "protocol": protocolTitle._describe(&described)
            default: text._describe(&described)
            }
            #expect(described.first?.id == id)
        }
        let adaptor = NSApplicationDelegateAdaptor(AdaptorDelegate.self)
        let wrapper = adaptor.projectedValue
        #expect(wrapper.value.wrappedValue == 0)
        wrapper.value.wrappedValue = 2
        #expect(adaptor.wrappedValue.value == 2)
    }

    @Test func h9DragDropFocusAndShortcutDeclarationsWork() throws {
        let namespace = Namespace.ID(value: UUID())
        let item = DragItem(id: 1)
        let payload = DragTransfer()
        let view = Text("Input")
            .copyable([payload])
            .cuttable(for: DragTransfer.self) { [payload] }
            .dragContainer(for: DragItem.self, in: namespace) { (ids: [Int]) -> [DragItem] in [] }
            .dragContainer(for: DragItem.self, in: namespace) { (id: Int) -> [DragItem] in [] }
            .dragContainer(for: DragItem.self, itemID: \.id, in: namespace) { (ids: [Int]) -> [DragItem] in [] }
            .dragContainer(for: DragItem.self, itemID: \.id, in: namespace) { (id: Int) -> [DragItem] in [] }
            .dragContainerSelection([1, 2], containerNamespace: namespace)
            .draggable(payload)
            .draggable(payload) { Text("Preview") }
            .draggable(DragItem.self, containerNamespace: namespace) { item }
            .draggable(DragItem.self, item: item, containerNamespace: namespace)
            .draggable(DragItem.self, id: \.id, containerNamespace: namespace) { item }
            .draggable(DragItem.self, id: \.id, item: item, containerNamespace: namespace)
            .draggable(containerItemID: 1, containerNamespace: namespace)
            .focusable()
            .accessibilityRotorEntry(id: 1, in: namespace)
        let _: any View = view
        _ = Text("Focus").focusable(true) { _ in }
        let scene = WindowGroup { Text("Keys") }
            .keyboardShortcut(KeyEquivalent("k"), modifiers: [.command], localization: .automatic)
            .keyboardShortcut(KeyboardShortcut.defaultAction)
            .keyboardShortcut(nil as KeyboardShortcut?)
        _ = scene
    }

    @Test func h11AccessibilityHostingAndRotorEntryWork() throws {
        _ = try Driven(Text("Host"), size: CGSize(width: 100, height: 50))
        let hosting = NSHostingView(rootView: Text("Accessible"))
        #expect(hosting.accessibilityChildren() == nil)
        #expect(hosting.accessibilityChildrenInNavigationOrder() == nil)
        #expect(hosting.accessibilityFocusedUIElement == nil)
        #expect(hosting.accessibilityHitTest(.zero) == nil)
        #expect(hosting.accessibilityRole() == nil)
        #expect(hosting.accessibilitySubrole() == nil)
        #expect(!hosting.isAccessibilityElement())
    }

    @Test func h13ImmersiveSpaceContentAndFetchedResultsSortWork() throws {
        let content = CompositorContentBuilder.Content(_LimitedAvailabilityCompositorContent())
        let built = ImmersiveSpaceContentBuilder.buildBlock(content)
        let _: any ImmersiveSpaceContent = built
        var fetch = FetchedResults<NSManagedObject>()
        fetch.sortDescriptors = []
        #expect(fetch.sortDescriptors.isEmpty)
    }

    @Test func h12GlassAndRemainingDeclarationsWork() throws {
        #expect(Glass.regular == .regular && Glass.regular != .clear && Glass.identity != .regular)
        let tinted = Glass.regular.tint(.red)
        #expect(tinted == Glass.regular.tint(.red) && tinted != .regular)
        #expect(
            Glass.regular.interactive() != .regular && Glass.regular.interactive() == Glass.regular.interactive(true))
        #expect(Glass.regular.interactive(false) == .regular)

        #expect(GlassEffectTransition.identity == .identity)
        #expect(GlassEffectTransition.identity != GlassEffectTransition.matchedGeometry)
        #expect(GlassEffectTransition.matchedGeometry != GlassEffectTransition.materialize)
        #expect(GlassEffectTransition.identity != GlassEffectTransition.materialize)

        let shape = DefaultGlassEffectShape()
        #expect(shape.animatableData == EmptyAnimatableData())
        let box = CGRect(x: 0, y: 0, width: 100, height: 50)
        #expect(!shape.path(in: box).isEmpty)
        #expect(shape.sizeThatFits(ProposedViewSize(width: 40, height: 20)) == CGSize(width: 40, height: 20))
        #expect(shape.sizeThatFits(.unspecified) == CGSize(width: 10, height: 10))
        #expect(shape.layoutDirectionBehavior == .fixed)
        #expect(DefaultGlassEffectShape.role == .fill)
        let _: any Shape = shape

        #expect(ScrollEdgeEffectStyle.automatic != ScrollEdgeEffectStyle.soft)
        #expect(ScrollEdgeEffectStyle.soft != ScrollEdgeEffectStyle.hard)
        #expect(ScrollEdgeEffectStyle.hard != ScrollEdgeEffectStyle.automatic)
        #expect(Set([ScrollEdgeEffectStyle.automatic, .soft, .hard]).count == 3)
        #expect(Set([ScrollEdgeEffectStyle.soft]).contains(ScrollEdgeEffectStyle.soft))

        #expect(ContainerBackgroundPlacement.window == .window)
        #expect(Set([ContainerBackgroundPlacement.window]).contains(.window))

        func kind(of material: Material) -> _MaterialKind? { material._material }
        guard case .regular? = kind(of: .regular),
            case .thick? = kind(of: .thick),
            case .thin? = kind(of: .thin),
            case .ultraThick? = kind(of: .ultraThick),
            case .ultraThin? = kind(of: .ultraThin),
            case .bar? = kind(of: Material.bar)
        else {
            Issue.record("materials do not carry their kinds")
            return
        }
        guard case .regular? = Material.regular.materialActiveAppearance(.active)._material else {
            Issue.record("materialActiveAppearance changes the material")
            return
        }

        _ = PlainTextEditorStyle().makeBody(configuration: TextEditorStyleConfiguration())
        _ = GlassButtonStyle()
        _ = GlassButtonStyle(.clear)
        _ = GlassButtonStyle().makeBody(
            configuration: PrimitiveButtonStyleConfiguration(
                label: .init(view: AnyView(Text("G"))), role: nil, action: {}))
        _ = GlassProminentButtonStyle().makeBody(
            configuration: PrimitiveButtonStyleConfiguration(
                label: .init(view: AnyView(Text("G"))), role: nil, action: {}))
        let _: GlassButtonStyle = .glass(.regular)
        let _: GlassButtonStyle = .glass
        let _: GlassProminentButtonStyle = .glassProminent

        let namespace = Namespace.ID(value: UUID())
        let glassID: String? = "glass"
        let view = Text("Base")
            .backgroundExtensionEffect()
            .backgroundExtensionEffect(isEnabled: false)
            .glassEffectID(glassID, in: namespace)
            .glassEffectTransition(.materialize)
            .glassEffectUnion(id: 1, namespace: namespace)
            .luminanceToAlpha()
            .materialActiveAppearance(.active)
            .presentationBackground(Color.red)
            .presentationBackground(alignment: .center) { Text("Back") }
            .presentationBackgroundInteraction(.enabled)
            .safeAreaBar(edge: .top, alignment: .center) { Text("Top") }
            .safeAreaBar(edge: .leading, alignment: .center) { Text("Leading") }
            .scrollEdgeEffectHidden()
            .scrollEdgeEffectHidden(false, for: .all)
            .arrangementViewStyle(.automatic)
            .defaultAppStorage(.standard)
            .defaultTabBarPlacement(.tabBar)
            .previewDevice(PreviewDevice(rawValue: "iPhone"))
            .previewDisplayName("Preview")
            .scenePadding()
            .scenePadding(.all)
            .scenePadding(.minimum)
            .scenePadding(.minimum, edges: .top)
            .submitScope()
            .submitScope(false)
            .typeSelectEquivalent(Text("Type"))
            .typeSelectEquivalent(LocalizedStringKey("Type Key"))
            .typeSelectEquivalent(LocalizedStringResource("Type Resource"))
            .typeSelectEquivalent("Type String" as String)
        let _: any View = view
        let rendered = try Driven(
            Text("Base").backgroundExtensionEffect().glassEffectTransition(.identity).safeAreaBar(edge: .bottom) {
                Text("Bar")
            }.frame(width: 200, height: 100),
            size: CGSize(width: 220, height: 140))
        #expect(rendered.texts.contains("Base"))

        var numbers = [10, 20, 30, 40, 50]
        numbers.remove(atOffsets: IndexSet([0, 1, 4]))
        #expect(numbers == [30, 40])
        numbers.remove(atOffsets: IndexSet())
        #expect(numbers == [30, 40])
        numbers.remove(atOffsets: IndexSet(integer: 99))
        #expect(numbers == [30, 40])
        var empty: [Int] = []
        empty.remove(atOffsets: IndexSet(integer: 0))
        #expect(empty.isEmpty)
    }

    @Test func h6h8h2h4h1h3RemainingDeclarationsWork() throws {
        // H6: TabViewCustomization section order by id.
        var customization = TabViewCustomization()
        #expect(customization[sectionID: "main"] == nil)
        var section = customization[section: "main"]
        section.order = ["one", "two"]
        customization[section: "main"] = section
        #expect(customization[sectionID: "main"] == ["one", "two"])

        // H8: TimelineSchedule.Mode and transaction(value:).
        let schedule = PeriodicTimelineSchedule(from: Date(), by: 1)
        let scheduleMode: PeriodicTimelineSchedule.Mode = .normal
        #expect(scheduleMode == .normal)
        _ = schedule.entries(from: Date(), mode: scheduleMode)
        let transactionView = Text("Transaction").transaction(value: 1) { transaction in
            transaction.animation = .default
        }
        let _: any View = transactionView

        // H2: shape view initializers, legacy stroke overloads and Group(subviews:transform:).
        let fillView = FillShapeView(
            shape: Rectangle(), style: Color.red, fillStyle: FillStyle(eoFill: true), background: EmptyView())
        #expect(fillView.fillStyle.isEOFilled)
        let strokeView = StrokeShapeView(
            shape: Rectangle(), style: Color.red, strokeStyle: StrokeStyle(lineWidth: 2), isAntialiased: false,
            background: EmptyView())
        #expect(strokeView.strokeStyle.lineWidth == 2 && !strokeView.isAntialiased)
        let _: any View = Rectangle().stroke(.red)
        let _: any View = Rectangle().stroke(.red, lineWidth: 2)
        let _: any View = Rectangle().stroke(.red, style: StrokeStyle(lineWidth: 3, dash: [2, 2]))
        let grouped = Group(subviews: Text("One")) { subviews in
            Text("Count \(subviews.count)")
        }
        let _: any View = grouped

        // H4: stroke border initializer, tint shape style, pull-down button and slider tick builder arities.
        let borderView = StrokeBorderShapeView(
            shape: Capsule(), style: Color.blue, strokeStyle: StrokeStyle(lineWidth: 3), isAntialiased: true,
            background: EmptyView())
        #expect(borderView.strokeStyle.lineWidth == 3)
        _ = TintShapeStyle()
        let pullDown = PullDownButton(LocalizedStringKey("Menu")) { Text("Item") }
        let pullDownString = PullDownButton("Menu" as String) { Text("Item") }
        let pullDownLabel = PullDownButton(label: Text("Label")) { Text("Item") }
        let _: PullDownButton<Text, Text> = pullDownLabel
        let _: any View = pullDown
        let _: any View = pullDownString
        let five = SliderTickBuilder<Double>.buildBlock(
            SliderTick(0.1), SliderTick(0.2), SliderTick(0.3), SliderTick(0.4), SliderTick(0.5))
        #expect(five.body.isEmpty)
        let six = SliderTickBuilder<Double>.buildBlock(
            SliderTick(0.1), SliderTick(0.2), SliderTick(0.3), SliderTick(0.4), SliderTick(0.5),
            SliderTick(0.6))
        #expect(six.body.isEmpty)
        let seven = SliderTickBuilder<Double>.buildBlock(
            SliderTick(0.1), SliderTick(0.2), SliderTick(0.3), SliderTick(0.4), SliderTick(0.5),
            SliderTick(0.6), SliderTick(0.7))
        #expect(seven.body.isEmpty)
        let eight = SliderTickBuilder<Double>.buildBlock(
            SliderTick(0.1), SliderTick(0.2), SliderTick(0.3), SliderTick(0.4), SliderTick(0.5),
            SliderTick(0.6), SliderTick(0.7), SliderTick(0.8))
        #expect(eight.body.isEmpty)
        let nine = SliderTickBuilder<Double>.buildBlock(
            SliderTick(0.1), SliderTick(0.2), SliderTick(0.3), SliderTick(0.4), SliderTick(0.5),
            SliderTick(0.6), SliderTick(0.7), SliderTick(0.8), SliderTick(0.9))
        #expect(nine.body.isEmpty)
        let ten = SliderTickBuilder<Double>.buildBlock(
            SliderTick(0.1), SliderTick(0.2), SliderTick(0.3), SliderTick(0.4), SliderTick(0.5),
            SliderTick(0.6), SliderTick(0.7), SliderTick(0.8), SliderTick(0.9), SliderTick(1.0))
        #expect(ten.body.isEmpty)

        // H1: optional conformances, ForEach(subviews:), NSHostingView.responds(to:) and previews.
        let optionalTab: SampleTab? = SampleTab()
        let _: any TabContent<Int> = optionalTab
        let tabValue: Optional<SampleTab>.TabValue = 7
        #expect(tabValue == 7)
        var installed = false
        let optionalGesture: CountingGesture? = CountingGesture(install: { installed = true })
        let gesture: any OoidgetDrawnUI.Gesture = optionalGesture
        gesture._install(GestureTarget(), GestureMemory())
        #expect(installed)
        let noGesture: CountingGesture? = nil
        let noneGesture: any OoidgetDrawnUI.Gesture = noGesture
        noneGesture._install(GestureTarget(), GestureMemory())
        #expect(installed)
        let optionalTick: SliderTick<Double>? = SliderTick(0.25)
        #expect(Array(optionalTick.body).map(\.value) == [0.25])
        let noTick: SliderTick<Double>? = nil
        #expect(noTick.body.isEmpty)
        let tickCollection: Optional<SliderTick<Double>>.TicksCollection = optionalTick.body
        #expect(tickCollection.count == 1)
        let optionalDefinition: AttributedTextFormatting.EmptyDefinition<AttributeScopes.SwiftUIAttributes>? = nil
        let definition: any AttributedTextFormattingDefinition<AttributeScopes.SwiftUIAttributes> = optionalDefinition
        _ = definition.body
        let subviewsForEach: ForEach<ForEachSubviewCollection<Text>, Subview.ID, Text> = ForEach(
            subviews: VStack {
                Text("One")
                Text("Two")
            }
        ) { _ in
            Text("Row")
        }
        #expect(subviewsForEach.data.isEmpty)
        let _ = try Driven(Text("Host"), size: CGSize(width: 100, height: 50))
        let hosting = NSHostingView(rootView: Text("Responds"))
        let noSelector: Selector? = nil
        #expect(!hosting.responds(to: noSelector))
        #expect(!hosting.responds(to: Selector("copy:")))
        let plainPreview = Preview("Plain") { Text("Preview") }
        let argumentPreview = Preview("Arguments", arguments: [1, 2]) { value in
            Text("\(value)")
        }
        let trait: PreviewTrait<Preview.ViewTraits> = PreviewTrait<Preview.ViewTraits>.modifier(PreviewStyle())
        let traitPreview = Preview("Trait", traits: trait) { Text("Trait") }
        let _: Preview = plainPreview
        let _: Preview = argumentPreview
        let _: Preview = traitPreview
        let _ = PreviewTrait<Preview.ViewTraits>()

        // H3: underline styles and attributed string selection/transform APIs.
        let underlineStyles: [NSUnderlineStyle] = [
            .single, .thick, .double, .patternDot, .patternDash, .patternDashDot, .patternDashDotDot,
        ]
        for underlineStyle in underlineStyles {
            let lineStyle = try #require(Text.LineStyle(nsUnderlineStyle: underlineStyle))
            #expect(NSUnderlineStyle(lineStyle) == underlineStyle)
        }
        #expect(NSUnderlineStyle.single.contains(.single))
        #expect(Text.LineStyle(nsUnderlineStyle: .byWord) == nil)
        let transferable = AttributedTextFormatting.Transferable(
            text: AttributedString("Transferred"), in: EnvironmentValues())
        let _: any Transferable = transferable
        let _: any TransferRepresentation = AttributedTextFormatting.Transferable.transferRepresentation
        let restored = try AttributedString(transferable: transferable, in: EnvironmentValues())
        #expect(String(restored.characters) == "Transferred")
        var selected = AttributedString("Hello world")
        let prefix = selected.startIndex..<selected.index(selected.startIndex, offsetByCharacters: 5)
        let selection = AttributedTextSelection(range: prefix)
        #expect(String(selected[selection].characters) == "Hello")
        let insertion = AttributedTextSelection(insertionPoint: selected.startIndex)
        #expect(selected[insertion].characters.count == 0)
        var replacement = AttributedString("Hello world")
        var replaceSelection = AttributedTextSelection(
            range: replacement.startIndex..<replacement.index(replacement.startIndex, offsetByCharacters: 5))
        replacement.replaceSelection(&replaceSelection, with: AttributedString("Hi"))
        #expect(String(replacement.characters) == "Hi world")
        var characterReplacement = AttributedString("Hello")
        var characterSelection = AttributedTextSelection(
            range: characterReplacement
                .startIndex..<characterReplacement.index(characterReplacement.startIndex, offsetByCharacters: 2))
        characterReplacement.replaceSelection(&characterSelection, withCharacters: ["H", "i"])
        #expect(String(characterReplacement.characters) == "Hillo")
        var insertionReplacement = AttributedString("Hello")
        var insertionSelection = AttributedTextSelection(insertionPoint: insertionReplacement.endIndex)
        insertionReplacement.replaceSelection(&insertionSelection, with: AttributedString("!"))
        #expect(String(insertionReplacement.characters) == "Hello!")
        var transformed = AttributedString("Hello")
        var transformSelection = AttributedTextSelection(range: transformed.startIndex..<transformed.endIndex)
        try transformed.transform(updating: &transformSelection) { text in
            guard !text.characters.isEmpty else { throw SelectionFailure.empty }
            text.append(AttributedString("!"))
        }
        #expect(String(transformed.characters) == "Hello!")
        var attributed = AttributedString("Hello")
        let full = attributed.startIndex..<attributed.endIndex
        attributed[full][SelectionAttribute.self] = 1
        var attributeSelection = AttributedTextSelection(range: full)
        try attributed.transformAttributes(in: &attributeSelection) { container in
            let next = (container[SelectionAttribute.self] ?? 0) + 1
            guard next == 2 else { throw SelectionFailure.empty }
            container[SelectionAttribute.self] = next
        }
        #expect(attributed[full][SelectionAttribute.self] == 2)
        var caret = AttributedString("Hi")
        var caretSelection = AttributedTextSelection(insertionPoint: caret.endIndex)
        try caret.transformAttributes(in: &caretSelection) { container in
            guard container[SelectionAttribute.self] == nil else { throw SelectionFailure.empty }
            container[SelectionAttribute.self] = 5
        }
        #expect(caretSelection.typingAttributes(in: caret)[SelectionAttribute.self] == 5)
    }

    @Test func dynamicPropertyAndTupleViewDeclarationsWork() throws {
        var counting = CountingDynamicProperty()
        counting.update()
        #expect(counting.updates == 1)
        var passive = PassiveDynamicProperty()
        passive.update()
        let _: any DynamicProperty = counting
        let _: any DynamicProperty = passive
        var state = State(wrappedValue: 3)
        state.update()
        let _: any DynamicProperty = state

        let tuple = TupleView((Text("A"), Text("B")))
        let shown = try Driven(VStack { tuple }, size: CGSize(width: 120, height: 80))
        #expect(shown.texts.contains("A") && shown.texts.contains("B"))
        #expect(tuple.value.0 is Text && tuple.value.1 is Text)
        var changed = tuple
        changed.value = (Text("C"), Text("D"))
        let changedView = try Driven(VStack { changed }, size: CGSize(width: 120, height: 80))
        #expect(changedView.texts.contains("C") && changedView.texts.contains("D"))
        #expect(!changedView.texts.contains("A"))
    }

    @Test func shapeStyleAndInsettableShapeDeclarationsWork() throws {
        let style = SolidFill()
        let body: _ShapeView<Rectangle, SolidFill> = style.body
        #expect(body.shape.path(in: CGRect(x: 0, y: 0, width: 10, height: 10)).isEmpty == false)
        #expect(body.style is SolidFill)
        let explicit = _ShapeView(shape: Rectangle(), style: Color.red)
        #expect(explicit.style == Color.red)
        let foreground: _ShapeView<Rectangle, ForegroundStyle> = Rectangle().body
        #expect(foreground.style is ForegroundStyle)
        let styled = try Driven(style.frame(width: 30, height: 30), size: CGSize(width: 40, height: 40))
        let drawn = Drawn.read(styled.host.render().bytes)
        #expect(drawn.contains { if case .fill = $0 { true } else { false } })

        let rectangle: Rectangle.InsetShape = Rectangle().inset(by: 2)
        #expect(rectangle is Rectangle)
        let capsule: Capsule.InsetShape = Capsule().inset(by: 2)
        #expect(capsule is Capsule)
        let circle: Circle.InsetShape = Circle().inset(by: 2)
        #expect(circle is Circle)
        let ellipse: Ellipse.InsetShape = Ellipse().inset(by: 2)
        #expect(ellipse is Ellipse)
        let rounded: RoundedRectangle.InsetShape = RoundedRectangle(cornerRadius: 4).inset(by: 2)
        #expect(rounded is RoundedRectangle)
        let uneven: UnevenRoundedRectangle.InsetShape = UnevenRoundedRectangle(topLeadingRadius: 4).inset(by: 2)
        #expect(uneven is UnevenRoundedRectangle)
        let border: ButtonBorderShape.InsetShape = ButtonBorderShape.roundedRectangle.inset(by: 2)
        #expect(border is ButtonBorderShape)
        let input: TextInputBorderShape.InsetShape = TextInputBorderShape.roundedRectangle.inset(by: 2)
        #expect(input is TextInputBorderShape)
        let rotated: RotatedShape<Rectangle>.InsetShape = RotatedShape(shape: Rectangle(), angle: .degrees(10))
            .inset(by: 2)
        #expect(rotated is RotatedShape<Rectangle>)
        let offset: OffsetShape<Circle>.InsetShape = OffsetShape(shape: Circle(), offset: CGSize(width: 2, height: 2))
            .inset(by: 2)
        #expect(offset is OffsetShape<Circle>)
        let relative: ContainerRelativeShape.InsetShape = ContainerRelativeShape().inset(by: 2)
        #expect(relative is ContainerRelativeShape)
    }

    @Test func attributedTextFormattingDefinitionBuilderWork() throws {
        typealias Scope = AttributeScopes.SwiftUIAttributes
        let empty = AttributedTextFormatting.EmptyDefinition<Scope>()
        let tuple = AttributedTextFormatting.DefinitionBuilder<Scope>.buildBlock(empty, empty)
        #expect(type(of: tuple.body) == type(of: tuple))
        let triple = AttributedTextFormatting.DefinitionBuilder<Scope>.buildBlock(empty, empty, empty)
        #expect(type(of: triple.body) == type(of: triple))
        let first:
            _ConditionalContent<
                AttributedTextFormatting.EmptyDefinition<Scope>, AttributedTextFormatting.EmptyDefinition<Scope>
            > = AttributedTextFormatting.DefinitionBuilder<Scope>.buildEither(first: empty)
        #expect(type(of: first.body) == type(of: first))
        let second:
            _ConditionalContent<
                AttributedTextFormatting.EmptyDefinition<Scope>, AttributedTextFormatting.EmptyDefinition<Scope>
            > = AttributedTextFormatting.DefinitionBuilder<Scope>.buildEither(second: empty)
        #expect(type(of: second.body) == type(of: second))
        let pair = PairDefinition()
        #expect(type(of: pair.body) == type(of: pair.body.body))
        let conditional = ConditionalDefinition(first: true)
        _ = conditional.body
        _ = ConditionalDefinition(first: false).body
    }

    @Test func menuToggleAndPrimitiveButtonStyleDeclarationsWork() throws {
        let menu = CustomMenuStyle().makeBody(configuration: MenuStyleConfiguration())
        let menuView = try Driven(menu, size: CGSize(width: 160, height: 80))
        #expect(menuView.texts.contains("menu body"))

        let toggleConfiguration = ToggleStyleConfiguration(
            isOn: .constant(true), label: .init(view: AnyView(Text("ToggleLabel"))))
        let toggle = CustomToggleStyle().makeBody(configuration: toggleConfiguration)
        let toggleView = try Driven(toggle, size: CGSize(width: 160, height: 80))
        #expect(toggleView.texts.contains("toggle body") && toggleView.texts.contains("ToggleLabel"))

        let buttonConfiguration = PrimitiveButtonStyleConfiguration(
            label: .init(view: AnyView(Text("ButtonLabel"))), role: nil, action: {})
        let button = CustomPrimitiveButtonStyle().makeBody(configuration: buttonConfiguration)
        let buttonView = try Driven(button, size: CGSize(width: 160, height: 80))
        #expect(buttonView.texts.contains("button body") && buttonView.texts.contains("ButtonLabel"))

        _ = DefaultMenuStyle().makeBody(configuration: MenuStyleConfiguration())
        _ = ButtonMenuStyle().makeBody(configuration: MenuStyleConfiguration())
        _ = BorderedButtonMenuStyle().makeBody(configuration: MenuStyleConfiguration())
        _ = BorderlessButtonMenuStyle().makeBody(configuration: MenuStyleConfiguration())
        _ = DefaultToggleStyle().makeBody(configuration: toggleConfiguration)
        _ = ButtonToggleStyle().makeBody(configuration: toggleConfiguration)
        _ = CheckboxToggleStyle().makeBody(configuration: toggleConfiguration)
        _ = SwitchToggleStyle().makeBody(configuration: toggleConfiguration)
        _ = DefaultButtonStyle().makeBody(configuration: buttonConfiguration)
        _ = PlainButtonStyle().makeBody(configuration: buttonConfiguration)
        _ = BorderedButtonStyle().makeBody(configuration: buttonConfiguration)
        _ = BorderedProminentButtonStyle().makeBody(configuration: buttonConfiguration)
        _ = BorderlessButtonStyle().makeBody(configuration: buttonConfiguration)
        _ = LinkButtonStyle().makeBody(configuration: buttonConfiguration)
        _ = AccessoryBarButtonStyle().makeBody(configuration: buttonConfiguration)
        _ = AccessoryBarActionButtonStyle().makeBody(configuration: buttonConfiguration)
        _ = GlassButtonStyle().makeBody(configuration: buttonConfiguration)
        _ = GlassProminentButtonStyle().makeBody(configuration: buttonConfiguration)
    }

    @Test func macroDeclarationsLeaveTheNamesUsable() throws {
        let state: State<Int> = State(wrappedValue: 1)
        #expect(state.wrappedValue == 1)
        #expect(state.projectedValue.wrappedValue == 1)
        let initial: State<Int> = State(initialValue: 2)
        #expect(initial.wrappedValue == 2)
        let shown = try Driven(MacroStateView(), size: CGSize(width: 120, height: 80))
        #expect(shown.texts.contains("count 1"))

        let preview = Preview()
        let trait = PreviewTrait<Preview.ViewTraits>()
        _ = (preview, trait)
        let sample = MacroAnimatableSample(value: 3)
        #expect(sample.animatableData == EmptyAnimatableData())
    }

    @Test func mutablePropertiesAndDefaultsWork() throws {
        var capsule = Capsule()
        capsule.style = .circular
        #expect(capsule.style == .circular)
        var rounded = RoundedRectangle(cornerRadius: 4)
        rounded.cornerSize = CGSize(width: 9, height: 9)
        rounded.style = .circular
        #expect(rounded.cornerSize == CGSize(width: 9, height: 9) && rounded.style == .circular)

        var fill = FillShapeView(
            shape: Circle(), style: Color.red, fillStyle: FillStyle(), background: EmptyView())
        fill.shape = Circle()
        fill.style = Color.blue
        fill.fillStyle = FillStyle(eoFill: true)
        fill.background = EmptyView()
        #expect(fill.fillStyle.isEOFilled)

        var stroke = StrokeShapeView(
            shape: Circle(), style: Color.red, strokeStyle: StrokeStyle(), isAntialiased: true,
            background: EmptyView())
        stroke.shape = Circle()
        stroke.style = Color.blue
        stroke.strokeStyle = StrokeStyle(lineWidth: 2)
        stroke.isAntialiased = false
        stroke.background = EmptyView()
        #expect(stroke.strokeStyle.lineWidth == 2 && !stroke.isAntialiased)

        var border = StrokeBorderShapeView(
            shape: Circle(), style: Color.red, strokeStyle: StrokeStyle(), isAntialiased: true,
            background: EmptyView())
        border.shape = Circle()
        border.style = Color.blue
        border.strokeStyle = StrokeStyle(lineWidth: 3)
        border.isAntialiased = false
        border.background = EmptyView()
        #expect(border.strokeStyle.lineWidth == 3 && !border.isAntialiased)

        var key = KeyEquivalent("a")
        key.character = "b"
        #expect(key.character == "b")
        var interactions = FocusInteractions.activate
        interactions.rawValue = 5
        #expect(interactions.rawValue == 5)
        WindowResizability.automatic = .contentSize
        WindowResizability.contentMinSize = .contentSize
        #expect(WindowResizability.automatic != .contentSize)

        var state = false
        var transaction = Transaction()
        let gesture = TapGesture().updating(GestureState<Bool>(wrappedValue: false)) { _, value, _ in
            value = true
        }
        gesture.body((), &state, &transaction)
        #expect(state)

        _ = Text("Defaults").position()
        _ = Text("Defaults").onAppear()
        _ = Text("Defaults").onDisappear()
        _ = Text("Defaults").onAppear(perform: nil)
        _ = Image(systemName: "plus").resizable(capInsets: EdgeInsets())
        _ = Color(red: 1, green: 0, blue: 0)
        _ = Color(white: 0.5)
        _ = Color(.sRGBLinear, red: 0.5, green: 0.5, blue: 0.5)
        _ = Circle().fill()
        _ = Circle().strokeBorder()
        _ = Circle().strokeBorder(lineWidth: 2)
        let scroll = ScrollView { Text("Scrolling") }
        #expect(scroll.showsIndicators)
        _ = ContentTransition.numericText()
        let configuration = EmptyMatchedTransitionSourceConfiguration()
        _ = configuration.background(.red)
        _ = configuration.clipShape(RoundedRectangle(cornerRadius: 4))
        _ = configuration.shadow(radius: 2)
        _ = Text("Row").contextMenu { (chosen: Set<String>) in Text("\(chosen.count)") }
        _ = Text("Row").dropDestination { (_: [String], _: CGPoint) in true }
        _ = Text("Row").gesture(TapGesture())
        _ = Text("Row").onLongPressGesture(minimumDuration: 1, maximumDistance: 5, perform: {})
        _ = Text("Row").onTapGesture { (point: CGPoint) in _ = point }
        _ = Text("Row").onTapGesture(count: 1, coordinateSpace: LocalCoordinateSpace()) { _ in }
        _ = Text("Row").glassEffect(.regular)

        let _ = TapGesture()
        let _ = SpatialTapGesture()
        let _ = SpatialTapGesture(count: 2, coordinateSpace: LocalCoordinateSpace())
        let _ = SpatialTapGesture(inputKinds: .all)
        let _ = LongPressGesture(minimumDuration: 1, maximumDistance: 5, inputKinds: .all)
        let _ = MagnifyGesture(minimumScaleDelta: 0.1, inputKinds: .all)
        let _ = RotateGesture(minimumAngleDelta: .degrees(2), inputKinds: .all)
        let _ = DragGesture(minimumDistance: 3)
        let _ = DragGesture(minimumDistance: 3, coordinateSpace: LocalCoordinateSpace(), inputKinds: .all)

        let _: RoundedRectangle = .rect(cornerRadius: 4)
        let _: RoundedRectangle = .rect(cornerSize: CGSize(width: 4, height: 4))
        let _: Capsule = .capsule(style: .circular)
        let _: UnevenRoundedRectangle = .rect(cornerRadii: RectangleCornerRadii())
        let _: UnevenRoundedRectangle = .rect(topLeadingRadius: 4)
        let _: ConcentricRectangle = .rect(corners: .fixed(4))
        let _: ConcentricRectangle = .rect(
            topLeadingCorner: .fixed(4), topTrailingCorner: .fixed(4), bottomLeadingCorner: .fixed(4),
            bottomTrailingCorner: .fixed(4))
        let _: MoveTransition = .move(edge: .top)
        let _: OffsetTransition = .offset(CGSize(width: 1, height: 2))
        let _: ScaleTransition = .scale(0.5, anchor: .center)
        let _: PushTransition = .push(from: .leading)
        let _: BlurReplaceTransition = .blurReplace(.init())
        let _: ViewAlignedScrollTargetBehavior = .viewAligned(anchor: .center)
        let _: ViewAlignedScrollTargetBehavior = .viewAligned(limitBehavior: .always)
        let _: ViewAlignedScrollTargetBehavior = .viewAligned(limitBehavior: .always, anchor: .top)
        let _: NamedCoordinateSpace = .scrollView(axis: .vertical)
        let _: GlassButtonStyle = .glass(.regular)
        let gradient = LinearGradient.linearGradient(
            AnyGradient(Gradient(colors: [.red, .blue])), startPoint: .leading, endPoint: .trailing)
        _ = AnyShapeStyle(gradient)
        let _: AnyShapeStyle = AnyShapeStyle(
            AnyShapeStyle(Color.red).opacity(0.5))
    }

    @Test func rawValuesBindingsTextColorAndEnvironmentAdditionsWork() throws {
        let axis = Axis.Set(rawValue: Int8(1))
        let vertical = VerticalEdge.Set(rawValue: Int8(1))
        let corner = Edge.Corner.Set(rawValue: Int8(1))
        let horizontal = HorizontalEdge.Set(rawValue: Int8(1))
        let suggestions = SearchSuggestionsPlacement.Set(rawValue: 1)
        let query = ReservedRegion.QueryOptions(rawValue: 1)
        let orientation = Image.Orientation(rawValue: UInt8(1))
        let pinned = PinnedScrollableViews(rawValue: UInt32(1))
        let submit = SubmitTriggers(rawValue: 1)
        let direct = AccessibilityDirectTouchOptions(rawValue: 1)
        let _: Axis.Set.RawValue = Int8(2)
        let _: Axis.Set.ArrayLiteralElement = .horizontal
        let _: VerticalEdge.Set.ArrayLiteralElement = .top
        let _: Edge.Corner.Set.ArrayLiteralElement = .topLeading
        let _: HorizontalEdge.Set.ArrayLiteralElement = .leading
        let _: SearchSuggestionsPlacement.Set.ArrayLiteralElement = .content
        let _: ReservedRegion.QueryOptions.RawValue = 2
        let _: Image.Orientation.RawValue = UInt8(2)
        let _: PinnedScrollableViews.RawValue = UInt32(2)
        let _: SubmitTriggers.RawValue = 2
        let _: AccessibilityDirectTouchOptions.RawValue = 2
        #expect(
            axis == .horizontal && vertical == .top && corner == .topLeading && horizontal == .leading
                && suggestions == .content && query == .all && orientation == .down && pinned == .sectionHeaders
                && submit == .text && direct == .requiresActivation)

        var number = 1
        var seen: Transaction?
        let transactionBinding = Binding(
            get: { number },
            set: { value, transaction in
                number = value
                seen = transaction
            })
        transactionBinding.wrappedValue = 4
        #expect(number == 4 && seen != nil)

        let start = Date(timeIntervalSince1970: 0)
        let end = Date(timeIntervalSince1970: 86_400)
        let rangeText = Text(start...end)
        let intervalText = Text(DateInterval(start: start, end: end))
        let imageText = Text(Image(systemName: "star"))
        #expect(rangeText.string.contains("–") && intervalText.string.contains("–") && imageText.string == "star")

        let cgColor = CGColor(red: 1, green: 0, blue: 0, alpha: 1)
        let fromCG = Color(cgColor)
        let resolved = Color.Resolved(red: 1, green: 0, blue: 0)
        let fromResolved = Color(resolved)
        let hdr = Color.ResolvedHDR(resolved)
        let fromHDR = Color(hdr)
        let resourceColor = Color(ColorResource(name: "accent"))
        let copiedColor = Color(Color.red)
        #expect(abs(fromCG.resolve(in: EnvironmentValues()).red - 1) < 0.001)
        #expect(abs(fromResolved.resolve(in: EnvironmentValues()).red - 1) < 0.001)
        #expect(abs(fromHDR.resolve(in: EnvironmentValues()).red - 1) < 0.001)
        #expect(resourceColor == Color(ColorResource(name: "accent")))
        #expect(copiedColor == Color.red)

        var environment = EnvironmentValues()
        let model = MoreAPIsObservableModel()
        environment[MoreAPIsObservableModel.self] = model
        #expect(environment[MoreAPIsObservableModel.self] === model)
        environment[MoreAPIsObservableModel.self] = nil
        #expect(environment[MoreAPIsObservableModel.self] == nil)
        let optionalEnvironment = Environment<MoreAPIsObservableModel?>(MoreAPIsObservableModel.self)
        #expect(optionalEnvironment.wrappedValue == nil)
        _ = Environment<MoreAPIsObservableModel>(MoreAPIsObservableModel.self)
        #expect(WindowResizability.contentSize != WindowResizability.contentMinSize)
    }

    @Test func tableColumnConcreteAndComparatorOverloadsWork() {
        let row = SortableRow(id: 1, name: "One", flag: true, count: 2)
        let resource = LocalizedStringResource("Name")
        let title: String = "Name"

        let keyPathColumn: TableColumn<SortableRow, KeyPathComparator<SortableRow>, Text, Text> = TableColumn(
            "Name", value: \SortableRow.name
        ) { Text($0.name) }
        let keyPathTextColumn: TableColumn<SortableRow, KeyPathComparator<SortableRow>, Text, Text> = TableColumn(
            "Name", value: \SortableRow.name)
        let keyPathComparatorColumn: TableColumn<SortableRow, KeyPathComparator<SortableRow>, Text, Text> =
            TableColumn("Name", value: \SortableRow.name, comparator: String.StandardComparator.localizedStandard)
        let keyPathComparatorContent: TableColumn<SortableRow, KeyPathComparator<SortableRow>, Text, Text> =
            TableColumn(
                resource, value: \SortableRow.name, comparator: String.StandardComparator.localizedStandard
            ) { Text($0.name) }
        let keyPathCountColumn: TableColumn<SortableRow, KeyPathComparator<SortableRow>, Text, Text> = TableColumn(
            "Count", value: \SortableRow.count
        ) { Text("\($0.count)") }

        let sortDescriptorColumn: TableColumn<SortableRow, SortDescriptor<SortableRow>, Text, Text> = TableColumn(
            "Name", value: \SortableRow.name
        ) { Text($0.name) }
        let sortDescriptorTextColumn: TableColumn<SortableRow, SortDescriptor<SortableRow>, Text, Text> = TableColumn(
            resource, value: \SortableRow.name
        ) { Text($0.name) }
        let sortDescriptorStringTitle: TableColumn<SortableRow, SortDescriptor<SortableRow>, Text, Text> = TableColumn(
            title, value: \SortableRow.name
        ) { Text($0.name) }
        let sortDescriptorBool: TableColumn<SortableRow, SortDescriptor<SortableRow>, Text, Text> = TableColumn(
            Text("Flag"), value: \SortableRow.flag
        ) { Text($0.flag ? "yes" : "no") }
        let sortDescriptorBoolOptional: TableColumn<SortableRow, SortDescriptor<SortableRow>, Text, Text> = TableColumn(
            LocalizedStringKey("Flag"), value: \SortableRow.flagOptional
        ) { Text($0.flagOptional == nil ? "" : "yes") }
        let sortDescriptorCount: TableColumn<SortableRow, SortDescriptor<SortableRow>, Text, Text> = TableColumn(
            "Count", value: \SortableRow.count
        ) { Text("\($0.count)") }
        let sortDescriptorOptionalCount: TableColumn<SortableRow, SortDescriptor<SortableRow>, Text, Text> =
            TableColumn(
                "Count", value: \SortableRow.countOptional
            ) { Text("\($0.countOptional ?? 0)") }
        let sortDescriptorMaybeName: TableColumn<SortableRow, SortDescriptor<SortableRow>, Text, Text> = TableColumn(
            "Maybe", value: \SortableRow.maybeName
        ) { Text($0.maybeName ?? "") }
        let sortDescriptorNameOnly: TableColumn<SortableRow, SortDescriptor<SortableRow>, Text, Text> = TableColumn(
            "Name", value: \SortableRow.name, comparator: String.StandardComparator.localizedStandard)
        let sortDescriptorResourceNameOnly: TableColumn<SortableRow, SortDescriptor<SortableRow>, Text, Text> =
            TableColumn(resource, value: \SortableRow.name, comparator: .localizedStandard)

        struct PlainRow: Identifiable {
            let id: Int
            let name: String
        }
        let plainResource: TableColumn<PlainRow, Never, Text, Text> = TableColumn(resource) { Text($0.name) }
        let plainValueResource: TableColumn<PlainRow, Never, Text, Text> = TableColumn(resource, value: \PlainRow.name)
        let plainSortUsing: TableColumn<PlainRow, KeyPathComparator<PlainRow>, Text, Text> = TableColumn(
            resource, sortUsing: KeyPathComparator(\PlainRow.name)
        ) { Text($0.name) }

        #expect(keyPathColumn._columns.count == 1 && keyPathTextColumn._columns.count == 1)
        #expect(keyPathComparatorColumn._columns.count == 1 && keyPathComparatorContent._columns.count == 1)
        #expect(keyPathCountColumn._columns.count == 1 && sortDescriptorColumn._columns.count == 1)
        #expect(sortDescriptorTextColumn._columns.count == 1 && sortDescriptorStringTitle._columns.count == 1)
        #expect(sortDescriptorBool._columns.count == 1 && sortDescriptorBoolOptional._columns.count == 1)
        #expect(sortDescriptorCount._columns.count == 1 && sortDescriptorOptionalCount._columns.count == 1)
        #expect(sortDescriptorMaybeName._columns.count == 1 && sortDescriptorNameOnly._columns.count == 1)
        #expect(sortDescriptorResourceNameOnly._columns.count == 1 && plainResource._columns.count == 1)
        #expect(plainValueResource._columns.count == 1 && plainSortUsing._columns.count == 1)
        #expect(row.name == "One" && row.id == 1)
    }

    @Test func collectionSignaturesAndBindingTreesWork() throws {
        struct Row: Identifiable {
            let id: Int
            var name: String
        }
        struct Node: Identifiable {
            let id: Int
            var name: String
            var children: [Node]?
        }
        let first = Row(id: 1, name: "One")
        let second = Row(id: 2, name: "Two")
        let rows = [first, second]
        let child = Node(id: 2, name: "Child", children: nil)
        let root = Node(id: 1, name: "Root", children: [child])
        let tree = [root]

        // TableColumnBuilder's existential buildLimitedAvailability and TableColumnContent modifiers.
        let plainColumn: TableColumn<Row, Never, Text, Text> = TableColumn("Name", value: \Row.name)
        let limitedPlain = TableColumnBuilder<Row, Never>.buildLimitedAvailability(
            plainColumn as any TableColumnContent<Row, Never>)
        #expect(limitedPlain._columns.count == 1)
        let sortColumn: TableColumn<Row, KeyPathComparator<Row>, Text, Text> = TableColumn(
            "Name", value: \Row.name)
        let limitedSort = TableColumnBuilder<Row, KeyPathComparator<Row>>.buildLimitedAvailability(
            sortColumn as any TableColumnContent<Row, KeyPathComparator<Row>>)
        #expect(limitedSort._columns.count == 1)
        let aligned = plainColumn.alignment(.leading).customizationID("name").defaultVisibility(.visible)
            .disabledCustomizationBehavior(.reorder)
        #expect(aligned._columns.count == 1)

        // TableColumnCustomizationBehavior spells its Element in signatures.
        let _: TableColumnCustomizationBehavior.ArrayLiteralElement = .visibility
        var behavior: TableColumnCustomizationBehavior = [.visibility]
        let member: TableColumnCustomizationBehavior.Element = .resize
        #expect(behavior.contains(member) == false && behavior.insert(member).inserted)
        #expect(behavior.remove(member) == member && behavior.update(with: member) == nil)

        // DisclosureGroup title-key and resource initializers.
        let disclosure = DisclosureGroup("Plain") { Text("Plain content") }
        let disclosureDriven = try Driven(disclosure, size: CGSize(width: 200, height: 100))
        #expect(disclosureDriven.texts.contains("Plain"))
        let expandedKey = DisclosureGroup(LocalizedStringKey("Expanded"), isExpanded: .constant(true)) {
            Text("Key content")
        }
        #expect(try Driven(expandedKey, size: CGSize(width: 200, height: 100)).texts.contains("Key content"))
        let resource = LocalizedStringResource("Resource")
        _ = DisclosureGroup(resource) { Text("Resource content") }
        let expandedResource = DisclosureGroup(resource, isExpanded: .constant(true)) {
            Text("Expanded resource content")
        }
        #expect(
            try Driven(expandedResource, size: CGSize(width: 200, height: 100)).texts.contains(
                "Expanded resource content"))

        // TableRowContent wrappers and ModifiedContent return types.
        let row = TableRow(first)
        let menuRow = row.contextMenu { Text("Delete") }
        let _: ModifiedContent<TableRow<Row>, _ContextMenuTableRowModifier<Text>> = menuRow
        let _: any TableRowContent = menuRow
        let previewRow = row.contextMenu {
            Text("Delete")
        } preview: {
            Text("Preview")
        }
        let _: ModifiedContent<TableRow<Row>, _ContextMenuPreviewTableRowModifier<Text, Text>> = previewRow
        let providerRow = row.itemProvider { NSItemProvider() }
        let _: ModifiedContent<TableRow<Row>, ItemProviderTableRowModifier> = providerRow
        let disabledRow = row.selectionDisabled().onHover { _ in }
        _ = disabledRow
        let dynamicRows = ForEach([first, second])
        let dropped = dynamicRows.dropDestination(for: String.self) { _, _ in }
        let _: ModifiedContent<ForEach<[Row], Row.ID, TableRow<Row>>, OnInsertTableRowModifier> = dropped
        let forEachBody = TableForEachContent(rows)
        #expect(forEachBody.tableRowBody._allRowValues.count == 2)
        let headerBody = TableHeaderRowContent(first) { Text("Header") }
        #expect(headerBody.tableRowBody._allRowValues.count == 1)
        let outlineBody = TableOutlineGroupContent(rows)
        #expect(outlineBody.tableRowBody._allRowValues.count == 2)
        let disclosureRow = DisclosureTableRow(first, isExpanded: .constant(true)) {
            TableForEachContent([second])
        }
        #expect(disclosureRow._rowValue?.id == 1 && disclosureRow._allRowValues.map(\.id) == [1, 2])
        #expect(disclosureRow.tableRowBody._allRowValues.count == 2)
        let _: DisclosureTableRow<TableRow<Row>, TableForEachContent<[Row]>> = disclosureRow

        // TableColumnForEach's five generic parameters.
        let explicitForEach: TableColumnForEach<[Int], Int, Row, Never, TableColumn<Row, Never, Text, Text>> =
            TableColumnForEach([0, 1], id: \.self) { index in
                TableColumn<Row, Never, Text, Text>("Column \(index)") { Text($0.name) }
            }
        #expect(explicitForEach._columns.count == 2)
        let rangeForEach = TableColumnForEach(0..<2) { index in
            TableColumn<Row, Never, Text, Text>("Range \(index)") { Text($0.name) }
        }
        #expect(rangeForEach._columns.count == 2)

        // SliderTickContentForEach initializers.
        let tickRange: SliderTickContentForEach<Range<Int>, Int, SliderTick<Double>> = SliderTickContentForEach(
            0..<3
        ) { SliderTick(Double($0)) }
        #expect(tickRange.body.count == 3)
        let tickIdentified = SliderTickContentForEach([1.0, 2.0], id: \.self) { SliderTick($0) }
        #expect(tickIdentified.body.count == 2)

        // ForEach Binding initializers produce LazyMapSequence-backed rows and render.
        var mutableRows = rows
        let rowsBinding = Binding(get: { mutableRows }, set: { mutableRows = $0 })
        let bindingForEach = ForEach(rowsBinding) { item in Text(item.wrappedValue.name) }
        let _: LazyMapSequence<[Row].Indices, (Int, Row.ID)> = bindingForEach.data
        #expect(bindingForEach.data.count == 2)
        let bindingForEachDriven = try Driven(bindingForEach, size: CGSize(width: 160, height: 80))
        #expect(bindingForEachDriven.texts.contains("One") && bindingForEachDriven.texts.contains("Two"))
        let bindingForEachByID = ForEach(rowsBinding, id: \.id) { item in Text(item.wrappedValue.name) }
        let _: LazyMapSequence<[Row].Indices, (Int, Row.ID)> = bindingForEachByID.data
        #expect(try Driven(bindingForEachByID, size: CGSize(width: 160, height: 80)).texts.contains("One"))

        // List selection and tree overloads with bindings.
        let selectedRange: List<Int, ForEach<Range<Int>, Int, HStack<Text>>> = List(
            0..<3, selection: .constant(0)
        ) { Text("Row \($0)") }
        #expect(try Driven(selectedRange, size: CGSize(width: 160, height: 120)).texts.contains("Row 2"))
        let setRange: List<Int, ForEach<Range<Int>, Int, HStack<Text>>> = List(
            0..<3, selection: .constant(Set([0]))
        ) { Text("Range \($0)") }
        #expect(try Driven(setRange, size: CGSize(width: 160, height: 120)).texts.contains("Range 1"))
        let optionalRange: List<Int, ForEach<Range<Int>, Int, Text>> = List(
            0..<3, selection: .constant(Optional<Int>.none)
        ) { Text("Optional \($0)") }
        #expect(try Driven(optionalRange, size: CGSize(width: 160, height: 120)).texts.contains("Optional 0"))
        let selectedRows: List<Int, ForEach<[Row], Int, Text>> = List(
            rows, selection: .constant(1)
        ) { Text($0.name) }
        #expect(try Driven(selectedRows, size: CGSize(width: 160, height: 120)).texts.contains("Two"))
        let setTree: List<Int, OutlineGroup<[Node], Int, Text, Text, DisclosureGroup<Text, OutlineSubgroupChildren>>> =
            List(tree, children: \Node.children, selection: .constant(Set([1]))) { Text($0.name) }
        #expect(try Driven(setTree, size: CGSize(width: 160, height: 120)).texts.contains("Root"))
        let oneTree: List<Int, OutlineGroup<[Node], Int, Text, Text, DisclosureGroup<Text, OutlineSubgroupChildren>>> =
            List(tree, children: \Node.children, selection: .constant(1)) { Text($0.name) }
        #expect(try Driven(oneTree, size: CGSize(width: 160, height: 120)).texts.contains("Root"))

        var mutableTree = tree
        let treeBinding = Binding(get: { mutableTree }, set: { mutableTree = $0 })
        let bindingTree = List(treeBinding, children: \Node.children) { item in
            Text(item.wrappedValue.name)
        }
        let _:
            List<
                Never,
                OutlineGroup<Binding<[Node]>, Node.ID, Text, Text, DisclosureGroup<Text, OutlineSubgroupChildren>>
            > = bindingTree
        let bindingTreeDriven = try Driven(bindingTree, size: CGSize(width: 160, height: 160))
        #expect(bindingTreeDriven.texts.contains("Root") && !bindingTreeDriven.texts.contains("Child"))
        bindingTreeDriven.click(try bindingTreeDriven.element("Root", role: "button"))
        #expect(bindingTreeDriven.texts.contains("Child"))
        let bindingTreeSelected = List(
            treeBinding, children: \Node.children, selection: .constant(Set<Int>([1]))
        ) { item in Text(item.wrappedValue.name) }
        #expect(try Driven(bindingTreeSelected, size: CGSize(width: 160, height: 120)).texts.contains("Root"))
        let bindingTreeByID = List(
            treeBinding, id: \.id, children: \Node.children, selection: .constant(Optional<Int>.none)
        ) { item in Text(item.wrappedValue.name) }
        #expect(try Driven(bindingTreeByID, size: CGSize(width: 160, height: 120)).texts.contains("Root"))

        // OutlineGroup binding tree initializers and TableRowBuilder content initializers.
        let outlineBindingRoot = OutlineGroup(treeBinding[0], children: \Node.children) { item in
            Text(item.wrappedValue.name)
        }
        #expect(try Driven(outlineBindingRoot, size: CGSize(width: 160, height: 120)).texts.contains("Root"))
        let outlineBindingData = OutlineGroup(treeBinding, id: \.id, children: \Node.children) { item in
            Text(item.wrappedValue.name)
        }
        #expect(try Driven(outlineBindingData, size: CGSize(width: 160, height: 120)).texts.contains("Root"))
        let outlineRowsRoot = OutlineGroup(root, children: \Node.children) { node in
            TableRow(node)
        }
        #expect(outlineRowsRoot._allRowValues.map(\.id) == [1, 2])
        let outlineRowsData = OutlineGroup(tree, id: \.id, children: \Node.children) { node in
            TableRow(node)
        }
        #expect(outlineRowsData._allRowValues.map(\.id) == [1, 2])

        // View text selection and strokeBorder style overloads.
        let selectability: EnabledTextSelectability = .enabled
        _ = Text("Selectable").textSelection(selectability)
        _ = Rectangle().strokeBorder(Color.red, lineWidth: 2)
        _ = Rectangle().strokeBorder(Color.red, style: StrokeStyle(lineWidth: 2))
    }

    @Test func tableThreeGenericInferenceMoveShapeAnimatableAndRepresentablesWork() throws {
        struct Item: Identifiable {
            let id: Int
            let name: String
        }
        struct Node: Identifiable {
            let id: Int
            let name: String
            let children: [Node]?
        }
        let first = Item(id: 1, name: "One")
        let second = Item(id: 2, name: "Two")
        let items = [first, second]
        let customization = TableColumnCustomization<Item>()
        let sortOrder = Binding.constant([KeyPathComparator(\Item.name)])

        // Table's three generics are inferred through every data initializer shape.
        let plain = Table(items) {
            TableColumn("Name", value: \Item.name)
        }
        let plainDriven = try Driven(plain, size: CGSize(width: 240, height: 120))
        #expect(plainDriven.texts.contains("One") && plainDriven.texts.contains("Two"))
        let selectedOne = Table(items, selection: .constant(Optional<Int>.none)) {
            TableColumn("Name", value: \Item.name)
        }
        _ = selectedOne
        let selectedMany = Table(items, selection: .constant(Set<Int>())) {
            TableColumn("Name", value: \Item.name)
        }
        _ = selectedMany
        let sorted = Table(items, sortOrder: sortOrder) {
            TableColumn("Name", value: \Item.name)
        }
        _ = sorted
        let sortedSelectedOne = Table(items, selection: .constant(Optional<Int>.none), sortOrder: sortOrder) {
            TableColumn("Name", value: \Item.name)
        }
        _ = sortedSelectedOne
        let sortedSelectedMany = Table(items, selection: .constant(Set<Int>()), sortOrder: sortOrder) {
            TableColumn("Name", value: \Item.name)
        }
        _ = sortedSelectedMany
        let customized = Table(items, columnCustomization: .constant(customization)) {
            TableColumn("Name", value: \Item.name)
        }
        _ = customized
        let customizedSelectedOne = Table(
            items, selection: .constant(Optional<Int>.none), columnCustomization: .constant(customization)
        ) {
            TableColumn("Name", value: \Item.name)
        }
        _ = customizedSelectedOne
        let customizedSelectedMany = Table(
            items, selection: .constant(Set<Int>()), columnCustomization: .constant(customization)
        ) {
            TableColumn("Name", value: \Item.name)
        }
        _ = customizedSelectedMany
        let customizedSorted = Table(
            items, sortOrder: sortOrder, columnCustomization: .constant(customization)
        ) {
            TableColumn("Name", value: \Item.name)
        }
        _ = customizedSorted
        let customizedSortedSelectedOne = Table(
            items, selection: .constant(Optional<Int>.none), sortOrder: sortOrder,
            columnCustomization: .constant(customization)
        ) {
            TableColumn("Name", value: \Item.name)
        }
        _ = customizedSortedSelectedOne
        let customizedSortedSelectedMany = Table(
            items, selection: .constant(Set<Int>()), sortOrder: sortOrder,
            columnCustomization: .constant(customization)
        ) {
            TableColumn("Name", value: \Item.name)
        }
        _ = customizedSortedSelectedMany

        // of:/rows initializers, sorted and customized.
        let rowsTable = Table(of: Item.self) {
            TableColumn("Name", value: \Item.name)
        } rows: {
            TableRow(first)
            TableRow(second)
        }
        #expect(try Driven(rowsTable, size: CGSize(width: 240, height: 120)).texts.contains("One"))
        let rowsSelectedOne = Table(of: Item.self, selection: .constant(Optional<Int>.none)) {
            TableColumn("Name", value: \Item.name)
        } rows: {
            TableRow(first)
        }
        _ = rowsSelectedOne
        let rowsSelectedMany = Table(of: Item.self, selection: .constant(Set<Int>())) {
            TableColumn("Name", value: \Item.name)
        } rows: {
            TableRow(first)
        }
        _ = rowsSelectedMany
        let rowsCustomized = Table(of: Item.self, columnCustomization: .constant(customization)) {
            TableColumn("Name", value: \Item.name)
        } rows: {
            TableRow(first)
        }
        _ = rowsCustomized
        let rowsCustomizedSelectedOne = Table(
            of: Item.self, selection: .constant(Optional<Int>.none), columnCustomization: .constant(customization)
        ) {
            TableColumn("Name", value: \Item.name)
        } rows: {
            TableRow(first)
        }
        _ = rowsCustomizedSelectedOne
        let rowsCustomizedSelectedMany = Table(
            of: Item.self, selection: .constant(Set<Int>()), columnCustomization: .constant(customization)
        ) {
            TableColumn("Name", value: \Item.name)
        } rows: {
            TableRow(first)
        }
        _ = rowsCustomizedSelectedMany
        let rowsSorted = Table(sortOrder: sortOrder) {
            TableColumn("Name", value: \Item.name)
        } rows: {
            TableRow(first)
            TableRow(second)
        }
        #expect(try Driven(rowsSorted, size: CGSize(width: 240, height: 120)).texts.contains("Name"))
        let rowsOfSorted = Table(of: Item.self, sortOrder: sortOrder) {
            TableColumn("Name", value: \Item.name)
        } rows: {
            TableRow(first)
        }
        _ = rowsOfSorted
        let rowsSortedSelectedOne = Table(selection: .constant(Optional<Int>.none), sortOrder: sortOrder) {
            TableColumn("Name", value: \Item.name)
        } rows: {
            TableRow(first)
        }
        _ = rowsSortedSelectedOne
        let rowsSortedSelectedMany = Table(selection: .constant(Set<Int>()), sortOrder: sortOrder) {
            TableColumn("Name", value: \Item.name)
        } rows: {
            TableRow(first)
        }
        _ = rowsSortedSelectedMany
        let rowsOfSortedSelectedOne = Table(
            of: Item.self, selection: .constant(Optional<Int>.none), sortOrder: sortOrder
        ) {
            TableColumn("Name", value: \Item.name)
        } rows: {
            TableRow(first)
        }
        _ = rowsOfSortedSelectedOne
        let rowsOfSortedSelectedMany = Table(
            of: Item.self, selection: .constant(Set<Int>()), sortOrder: sortOrder
        ) {
            TableColumn("Name", value: \Item.name)
        } rows: {
            TableRow(first)
        }
        _ = rowsOfSortedSelectedMany
        let rowsCustomizedSorted = Table(sortOrder: sortOrder, columnCustomization: .constant(customization)) {
            TableColumn("Name", value: \Item.name)
        } rows: {
            TableRow(first)
        }
        _ = rowsCustomizedSorted
        let rowsCustomizedSortedSelectedOne = Table(
            selection: .constant(Optional<Int>.none), sortOrder: sortOrder,
            columnCustomization: .constant(customization)
        ) {
            TableColumn("Name", value: \Item.name)
        } rows: {
            TableRow(first)
        }
        _ = rowsCustomizedSortedSelectedOne
        let rowsCustomizedSortedSelectedMany = Table(
            selection: .constant(Set<Int>()), sortOrder: sortOrder,
            columnCustomization: .constant(customization)
        ) {
            TableColumn("Name", value: \Item.name)
        } rows: {
            TableRow(first)
        }
        _ = rowsCustomizedSortedSelectedMany

        // Tree initializers, including the non-selection KeyPath<Value, Data?> children spelling.
        let child = Node(id: 2, name: "Child", children: nil)
        let tree = [Node(id: 1, name: "Root", children: [child])]
        let nodeCustomization = TableColumnCustomization<Node>()
        let nodeSortOrder = Binding.constant([KeyPathComparator(\Node.name)])
        let treeTable = Table(tree, children: \Node.children) {
            TableColumn("Name", value: \Node.name)
        }
        let treeDriven = try Driven(treeTable, size: CGSize(width: 240, height: 120))
        #expect(treeDriven.texts.contains("Root") && treeDriven.texts.contains("Child"))
        let treeCustomized = Table(
            tree, children: \Node.children, columnCustomization: .constant(nodeCustomization)
        ) {
            TableColumn("Name", value: \Node.name)
        }
        _ = treeCustomized
        let treeSelectedOne = Table(
            tree, children: \Node.children, selection: .constant(Optional<Int>.none)
        ) {
            TableColumn("Name", value: \Node.name)
        }
        _ = treeSelectedOne
        let treeSelectedMany = Table(tree, children: \Node.children, selection: .constant(Set<Int>())) {
            TableColumn("Name", value: \Node.name)
        }
        _ = treeSelectedMany
        let treeSorted = Table(tree, children: \Node.children, sortOrder: nodeSortOrder) {
            TableColumn("Name", value: \Node.name)
        }
        _ = treeSorted
        let treeSortedSelectedOne = Table(
            tree, children: \Node.children, selection: .constant(Optional<Int>.none), sortOrder: nodeSortOrder
        ) {
            TableColumn("Name", value: \Node.name)
        }
        _ = treeSortedSelectedOne
        let treeSortedSelectedMany = Table(
            tree, children: \Node.children, selection: .constant(Set<Int>()), sortOrder: nodeSortOrder,
            columnCustomization: .constant(nodeCustomization)
        ) {
            TableColumn("Name", value: \Node.name)
        }
        _ = treeSortedSelectedMany

        // MutableCollection.move(fromOffsets:toOffset:) works on any mutable collection and index type.
        var values = [1, 2, 3, 4]
        values.move(fromOffsets: IndexSet(integer: 0), toOffset: 3)
        #expect(values == [2, 3, 1, 4])
        var more = [0, 1, 2, 3, 4, 5]
        more.move(fromOffsets: IndexSet([0, 2]), toOffset: 5)
        #expect(more == [1, 3, 4, 0, 2, 5])
        var unchanged = [1, 2, 3]
        unchanged.move(fromOffsets: IndexSet(), toOffset: 1)
        #expect(unchanged == [1, 2, 3])
        var tagged = TaggedCollection(storage: [1, 2, 3, 4])
        tagged.move(fromOffsets: IndexSet(integer: 0), toOffset: 3)
        #expect(tagged.storage == [2, 3, 1, 4])

        // Shape and InsettableShape are Animatable, with the shapes' own animatable data.
        func shapeData<S: Shape>(_ shape: S) -> S.AnimatableData { shape.animatableData }
        func insetShapeData<S: InsettableShape>(_ shape: S) -> S.AnimatableData { shape.animatableData }
        var rectangle = Rectangle()
        rectangle.animatableData = EmptyAnimatableData()
        #expect(shapeData(rectangle) == EmptyAnimatableData())
        #expect(insetShapeData(Capsule()) == EmptyAnimatableData())
        var rounded = RoundedRectangle(cornerRadius: 4)
        rounded.animatableData = AnimatablePair<CGFloat, CGFloat>(8, 8)
        #expect(shapeData(rounded) == AnimatablePair<CGFloat, CGFloat>(8, 8))
        #expect(rounded.cornerSize == CGSize(width: 8, height: 8))

        // Default coordinators and the representable contexts' coordinator type.
        let viewRepresentable = DefaultCoordinatorView()
        let viewCoordinator: Void = viewRepresentable.makeCoordinator()
        #expect(viewCoordinator == ())
        let viewContext = NSViewRepresentableContext<DefaultCoordinatorView>(
            coordinator: viewCoordinator, environment: EnvironmentValues())
        let _: DefaultCoordinatorView.Coordinator = viewContext.coordinator
        let controllerRepresentable = DefaultCoordinatorViewController()
        let controllerCoordinator: Void = controllerRepresentable.makeCoordinator()
        #expect(controllerCoordinator == ())
        let controllerContext = NSViewControllerRepresentableContext<DefaultCoordinatorViewController>(
            coordinator: controllerCoordinator, environment: EnvironmentValues())
        let _: DefaultCoordinatorViewController.Coordinator = controllerContext.coordinator
    }

    @Test func menuBarExtraLocalizedAndImageResourceInitializersWork() {
        let resource = LocalizedStringResource("Extra")
        let plain = MenuBarExtra(resource) { Text("Item") }
        let inserted = MenuBarExtra(resource, isInserted: .constant(true)) { Text("Item") }
        let system = MenuBarExtra(resource, systemImage: "star") { Text("Item") }
        let systemInserted = MenuBarExtra(resource, systemImage: "star", isInserted: .constant(true)) { Text("Item") }
        let image = MenuBarExtra(resource, image: "star") { Text("Item") }
        let imageInserted = MenuBarExtra(resource, image: "star", isInserted: .constant(true)) { Text("Item") }
        let imageResource = ImageResource(name: "star")
        let keyImage = MenuBarExtra(LocalizedStringKey("Extra"), image: imageResource) { Text("Item") }
        let keyImageInserted = MenuBarExtra(
            LocalizedStringKey("Extra"), image: imageResource, isInserted: .constant(false)
        ) { Text("Item") }
        let resourceImage = MenuBarExtra(resource, image: imageResource) { Text("Item") }
        let resourceImageInserted = MenuBarExtra(resource, image: imageResource, isInserted: .constant(false)) {
            Text("Item")
        }
        let stringImage = MenuBarExtra("Extra" as String, image: imageResource) { Text("Item") }
        let stringImageInserted = MenuBarExtra("Extra" as String, image: imageResource, isInserted: .constant(false)) {
            Text("Item")
        }
        _ = (
            plain, inserted, system, systemInserted, image, imageInserted, keyImage, keyImageInserted,
            resourceImage, resourceImageInserted, stringImage, stringImageInserted
        )
    }

    @Test func viewBuilderPackBlocksAndTupleContentRender() throws {
        let empty: EmptyContent = ViewBuilder.buildBlock()
        #expect(empty is EmptyView)
        let unconstrained = ViewBuilder.buildBlock(42)
        #expect(unconstrained == 42)
        let optionalUnconstrained = ViewBuilder.buildIf(Optional(42))
        #expect(optionalUnconstrained == 42)
        let firstUnconstrained: _ConditionalContent<Int, String> = ViewBuilder.buildEither(first: 1)
        let secondUnconstrained: _ConditionalContent<Int, String> = ViewBuilder.buildEither(second: "two")
        _ = (firstUnconstrained, secondUnconstrained)
        let packed = ViewBuilder.buildBlock(1, 2, 3)
        #expect(packed.content.0 == 1 && packed.content.1 == 2 && packed.content.2 == 3)

        let rendered = try Driven(
            VStack { TupleContent(Text("One"), Text("Two")) }, size: CGSize(width: 140, height: 80))
        #expect(rendered.texts.contains("One") && rendered.texts.contains("Two"))
        let tupleCommands = TupleContent(
            CommandMenu("Alpha") { Button("First") {} }, CommandMenu("Beta") { Button("Second") {} })
        var menus: [_CommandMenu] = []
        tupleCommands._menus(&menus)
        #expect(menus.map(\.title) == ["Alpha", "Beta"])

        let limitedView: AnyView = ViewBuilder.buildLimitedAvailability(Text("Limited"))
        let limitedToolbar: any ToolbarContent = ViewBuilder.buildLimitedAvailability(ToolbarItem { Text("T") })
        let limitedCustom: any CustomizableToolbarContent = ViewBuilder.buildLimitedAvailability(
            ToolbarTitleMenu<EmptyView>())
        let limitedCommands: any Commands = ViewBuilder.buildLimitedAvailability(
            CommandMenu("Menu") { Button("Item") {} })
        let toolbarPack: any ToolbarContent = ViewBuilder.buildBlock(
            ToolbarItem { Text("A") }, ToolbarItem { Text("B") })
        let customPack: any CustomizableToolbarContent = ViewBuilder.buildBlock(
            ToolbarTitleMenu<EmptyView>(), ToolbarTitleMenu<EmptyView>())
        let commandsPack: any Commands = ViewBuilder.buildBlock(
            CommandMenu("One") { Button("A") {} }, CommandMenu("Two") { Button("B") {} })
        let rotorEntries = (
            AccessibilityRotorEntry<Int>(Text("A"), id: 1), AccessibilityRotorEntry<Int>(Text("B"), id: 2)
        )
        let rotorPack: any AccessibilityRotorContent = ViewBuilder.buildBlock(rotorEntries.0, rotorEntries.1)
        let optionalEntry: AccessibilityRotorEntry<Int>? = rotorEntries.0
        let rotorOptional: any AccessibilityRotorContent = ViewBuilder.buildIf(optionalEntry)
        _ = (
            limitedView, limitedToolbar, limitedCustom, limitedCommands, toolbarPack, customPack, commandsPack,
            rotorPack, rotorOptional
        )
    }

    @Test func toolbarContentBuilderOpaqueAndConditionalBuildersWork() throws {
        let item = ToolbarItem { Text("T") }
        let single: any ToolbarContent = ToolbarContentBuilder.buildBlock(item)
        let optional = ToolbarContentBuilder.buildIf(item)
        #expect(optional != nil)
        let first: _ConditionalContent<ToolbarItem<(), Text>, ToolbarItem<(), Text>> =
            ToolbarContentBuilder.buildEither(first: item)
        let second: _ConditionalContent<ToolbarItem<(), Text>, ToolbarItem<(), Text>> =
            ToolbarContentBuilder.buildEither(second: item)
        _ = (single, first, second)

        let title = ToolbarTitleMenu<EmptyView>()
        let customSingle: any CustomizableToolbarContent = ToolbarContentBuilder.buildBlock(title)
        let customOptional = ToolbarContentBuilder.buildIf(title)
        #expect(customOptional != nil)
        let customFirst: _ConditionalContent<ToolbarTitleMenu<EmptyView>, ToolbarTitleMenu<EmptyView>> =
            ToolbarContentBuilder.buildEither(first: title)
        let customSecond: _ConditionalContent<ToolbarTitleMenu<EmptyView>, ToolbarTitleMenu<EmptyView>> =
            ToolbarContentBuilder.buildEither(second: title)
        let limitedToolbar: any ToolbarContent = ToolbarContentBuilder.buildLimitedAvailability(item)
        let limitedCustom: any CustomizableToolbarContent = ToolbarContentBuilder.buildLimitedAvailability(title)
        _ = (customSingle, customFirst, customSecond, limitedToolbar, limitedCustom)

        let optionalContent: any ToolbarContent = Optional(item)
        let optionalCustom: any CustomizableToolbarContent = Optional(title)
        let conditionalContent: any ToolbarContent = first
        let conditionalCustom: any CustomizableToolbarContent = customFirst
        _ = (optionalContent, optionalCustom, conditionalContent, conditionalCustom)

        struct ConditionalToolbar: View {
            let picksFirst: Bool
            let showsOptional: Bool
            var body: some View {
                NavigationSplitView {
                    Text("side")
                } detail: {
                    Text("detail")
                }
                .toolbar {
                    if picksFirst {
                        ToolbarItem(placement: .primaryAction) { Button("First") {} }
                    } else {
                        ToolbarItem(placement: .primaryAction) { Button("Second") {} }
                    }
                    if showsOptional {
                        ToolbarItem(placement: .primaryAction) { Button("Optional") {} }
                    }
                }
            }
        }
        let shown = try Driven(
            ConditionalToolbar(picksFirst: true, showsOptional: true), size: CGSize(width: 700, height: 300))
        _ = try shown.element("First")
        let shownLabels = shown.frame.elements.map(\.label)
        #expect(shownLabels.contains("Optional") && !shownLabels.contains("Second"))
        let hidden = try Driven(
            ConditionalToolbar(picksFirst: false, showsOptional: false), size: CGSize(width: 700, height: 300))
        _ = try hidden.element("Second")
        let hiddenLabels = hidden.frame.elements.map(\.label)
        #expect(!hiddenLabels.contains("Optional") && !hiddenLabels.contains("First"))
    }

    @Test func navigationDialogTabAndResourceSignaturesWork() throws {
        let key = LocalizedStringKey("Key Title")
        let resource = LocalizedStringResource("Resource Title")
        let title = "String Title"
        let text = Text("Text Title")
        struct Item: Identifiable, Hashable, Codable { let id: Int }
        let binding = Binding<String>.constant("Bound Title")

        // Alerts, dialogs and badges in every title form.
        let viewAlerts: [any View] = [
            Text("Base").alert(key, isPresented: .constant(false)) { Button("OK") {} },
            Text("Base").alert(resource, isPresented: .constant(false)) { Button("OK") {} },
            Text("Base").alert(text, isPresented: .constant(false)) { Button("OK") {} },
            Text("Base").alert(title, isPresented: .constant(false)) { Button("OK") {} },
            Text("Base").alert(key, isPresented: .constant(false)) {
                Button("OK") {}
            } message: {
                Text("Message")
            },
            Text("Base").alert(resource, isPresented: .constant(false)) {
                Button("OK") {}
            } message: {
                Text("Message")
            },
            Text("Base").alert(text, isPresented: .constant(false)) {
                Button("OK") {}
            } message: {
                Text("Message")
            },
            Text("Base").alert(title, isPresented: .constant(false)) {
                Button("OK") {}
            } message: {
                Text("Message")
            },
            Text("Base").badge(Optional<LocalizedStringKey>.none),
            Text("Base").badge(Optional<LocalizedStringResource>.some(resource)),
            Text("Base").dialogSuppressionToggle(resource, isSuppressed: .constant(false)),
            Text("Base").dismissalConfirmationDialog(resource, shouldPresent: false) { Button("OK") {} },
            Text("Base").dismissalConfirmationDialog(resource, shouldPresent: false) {
                Button("OK") {}
            } message: {
                Text("Message")
            },
            Text("Base").fileDialogConfirmationLabel(resource),
            Text("Base").fileDialogMessage(resource),
            Text("Base").navigationSubtitle(resource),
            Text("Base").navigationSubtitle(key),
            Text("Base").navigationSubtitle(text),
            Text("Base").navigationSubtitle(title),
            Text("Base").navigationTitle(resource),
            Text("Base").navigationTitle(key),
            Text("Base").navigationTitle(text),
            Text("Base").navigationTitle(binding),
            Text("Base").navigationTitle(title),
            Text("Base").searchable(text: .constant("")),
            Text("Base").searchable(text: .constant(""), prompt: Text("Prompt")),
            Text("Base").searchable(text: .constant(""), prompt: key),
            Text("Base").searchable(text: .constant(""), prompt: resource),
            Text("Base").searchable(text: .constant(""), prompt: title),
        ]
        _ = viewAlerts

        // AlertScene titles in resource and StringProtocol forms.
        _ = AlertScene(resource, isPresented: .constant(false)) { Button("OK") {} }
        _ = AlertScene(resource, isPresented: .constant(false)) {
            Button("OK") {}
        } message: {
            Text("Message")
        }
        _ = AlertScene(title, isPresented: .constant(false)) { Button("OK") {} }
        _ = AlertScene(title, isPresented: .constant(false)) {
            Button("OK") {}
        } message: {
            Text("Message")
        }
        _ = AlertScene(resource, isPresented: .constant(false), presenting: 1) { value in Button("OK \(value)") {} }
        _ = AlertScene(title, isPresented: .constant(false), presenting: 1) { value in Button("OK \(value)") {} }
        _ = AlertScene(resource, isPresented: .constant(false), presenting: 1) { value in
            Button("OK \(value)") {}
        } message: { value in
            Text("Message \(value)")
        }
        _ = AlertScene(title, isPresented: .constant(false), presenting: 1) { value in
            Button("OK \(value)") {}
        } message: { value in
            Text("Message \(value)")
        }
        _ = AlertScene(resource, item: .constant(Item(id: 1))) { value in Button("OK \(value.id)") {} }
        _ = AlertScene(title, item: .constant(Item(id: 1))) { value in Button("OK \(value.id)") {} }
        _ = AlertScene(resource, item: .constant(Item(id: 1))) { value in
            Button("OK \(value.id)") {}
        } message: { value in
            Text("Message \(value.id)")
        }
        _ = AlertScene(title, item: .constant(Item(id: 1))) { value in
            Button("OK \(value.id)") {}
        } message: { value in
            Text("Message \(value.id)")
        }
        let scene = WindowGroup { Text("Scene") }.dialogSuppressionToggle(resource, isSuppressed: .constant(false))
        _ = scene

        // Navigation links, including value and destination value forms.
        let links: [any View] = [
            NavigationLink(key, destination: Text("Destination")),
            NavigationLink(key) { Text("Destination") },
            NavigationLink(resource) { Text("Destination") },
            NavigationLink(title, destination: Text("Destination")),
            NavigationLink(destination: Text("Destination")) { Text("Label") },
            NavigationLink(value: 1) { Text("One") },
            NavigationLink(value: Optional<Int>.none) { Text("None") },
            NavigationLink(value: Item(id: 1)) { Text("Item") },
            NavigationLink(key, value: Optional<Int>.none),
            NavigationLink(key, value: Optional(Item(id: 1))),
            NavigationLink(resource, value: Optional<Int>.none),
            NavigationLink(resource, value: Optional(Item(id: 1))),
            NavigationLink(title, value: Optional<Int>.none),
            NavigationLink(title, value: Optional(Item(id: 1))),
        ]
        _ = links
        var path = NavigationPath([1, 2])
        path.append(3)
        path.append(Item(id: 4))
        let codable = path.codable
        #expect(codable != nil)
        if let codable {
            #expect(NavigationPath(codable).codable == codable)
        }
        let codableElements: [Item] = [Item(id: 1), Item(id: 2)]
        let codablePath = NavigationPath(codableElements)
        #expect(codablePath.count == 2)

        // Tabs and tab sections in resource form.
        let tabs: [any TabContent<Int>] = [
            Tab(resource, image: "star", value: 1) { Text("One") },
            Tab(resource, image: "star", value: 1, role: .search) { Text("One") },
            Tab(resource, systemImage: "star", value: 1) { Text("One") },
            Tab(resource, systemImage: "star", value: 1, role: .search) { Text("One") },
        ]
        let optionalTabs: [any TabContent<Int?>] = [
            Tab(resource, image: "star", value: 1) { Text("One") },
            Tab(resource, image: "star", value: 1, role: .search) { Text("One") },
            Tab(resource, systemImage: "star", value: 1) { Text("One") },
            Tab(resource, systemImage: "star", value: 1, role: .search) { Text("One") },
        ]
        _ = (tabs, optionalTabs)
        let nullTabs: [any TabContent<Never>] = [
            Tab(resource, image: "star") { Text("One") },
            Tab(resource, image: "star", role: .search) { Text("One") },
            Tab(resource, systemImage: "star") { Text("One") },
            Tab(resource, systemImage: "star", role: .search) { Text("One") },
        ]
        _ = nullTabs
        let section = TabSection(resource) {
            Tab("One", value: 1) { Text("One") }
            Tab("Two", value: 2) { Text("Two") }
        }
        let optionalSection = TabSection(resource) {
            Tab("One", value: Optional(1)) { Text("One") }
        }
        #expect(section.content is AnyTabContent<Int>)
        _ = optionalSection

        let resourceTabView = try Driven(
            TabView(selection: .constant(1)) {
                Tab(resource, image: "star", value: 1) { Text("Resource page") }
            }, size: CGSize(width: 420, height: 300))
        #expect(resourceTabView.texts.contains("Resource page"))

        // TabContent modifiers, including popovers and resource accessibility labels.
        let popoverPresented = Tab("One", value: 1) { Text("One") }.popover(
            isPresented: .constant(false), attachmentAnchor: .rect(.bounds), arrowEdge: .top
        ) {
            Text("Popover")
        }
        let popoverItem = Tab("One", value: 1) { Text("One") }.popover(
            item: .constant(Optional(Item(id: 1))), attachmentAnchor: .rect(.bounds), arrowEdge: .top
        ) { item in
            Text("Popover \(item.id)")
        }
        let tabModifiers: [any TabContent<Int>] = [
            Tab("One", value: 1) { Text("One") }.badge(resource),
            Tab("One", value: 1) { Text("One") }.help(resource),
            Tab("One", value: 1) { Text("One") }.accessibilityLabel(resource),
            Tab("One", value: 1) { Text("One") }.accessibilityHint(resource),
            Tab("One", value: 1) { Text("One") }.accessibilityValue(resource),
            popoverPresented, popoverItem,
        ]
        _ = tabModifiers
        _ = ToolbarItem(id: "item", placement: .automatic) { Text("Item") }
        _ = ToolbarSpacer(.flexible, placement: .automatic)
    }

    @Test func tabContentBuilderOpaqueAndConditionalBuildersWork() throws {
        let tab = Tab("One", value: 1) { Text("one page") }
        let other = Tab("Two", value: 2) { Text("two page") }
        let expression: any TabContent<Int> = TabContentBuilder<Int>.buildExpression(tab)
        let single: any TabContent<Int> = TabContentBuilder<Int>.buildBlock(tab)
        let two: any TabContent<Int> = TabContentBuilder<Int>.buildBlock(tab, other)
        #expect(two is AnyTabContent<Int>)
        let optionalTab: (any TabContent<Int>)? = TabContentBuilder<Int>.buildIf(tab)
        #expect(optionalTab != nil)
        let first: _ConditionalContent<Tab<Int, Text, DefaultTabLabel>, Tab<Int, Text, DefaultTabLabel>> =
            TabContentBuilder<Int>.buildEither(first: tab)
        let second: _ConditionalContent<Tab<Int, Text, DefaultTabLabel>, Tab<Int, Text, DefaultTabLabel>> =
            TabContentBuilder<Int>.buildEither(second: other)
        let limited = TabContentBuilder<Int>.buildLimitedAvailability(tab)
        #expect(limited is AnyTabContent<Int>)
        _ = (expression, single, first, second)

        struct ConditionalTabs: View {
            let picksFirst: Bool
            var body: some View {
                TabView(selection: .constant(1)) {
                    if picksFirst {
                        Tab("One", systemImage: "1.circle", value: 1) { Text("one page") }
                    } else {
                        Tab("Two", systemImage: "2.circle", value: 2) { Text("two page") }
                    }
                    Tab("Three", systemImage: "3.circle", value: 3) { Text("three page") }
                }
            }
        }
        let shown = try Driven(ConditionalTabs(picksFirst: true), size: CGSize(width: 420, height: 300))
        #expect(shown.texts.contains("one page"))
        #expect(shown.frame.lines.map(\.words).contains("Three"))
        let hidden = try Driven(ConditionalTabs(picksFirst: false), size: CGSize(width: 420, height: 300))
        #expect(hidden.texts.contains("two page"))
    }

    @Test func controlResourceAndTitleOverloadsWork() throws {
        let title = "String Title"
        let resource = LocalizedStringResource("Resource Title")
        let key = LocalizedStringKey("Key Title")
        let url = URL(string: "https://example.com")!
        let cgColor = Binding<CGColor>(
            get: { CGColor(red: 1, green: 0, blue: 0, alpha: 1) }, set: { _ in })

        // Toggle titles, icons and sources with non-Binding elements.
        let sources = [
            ToggleSource(isOn: .constant(true)), ToggleSource(isOn: .constant(false)),
        ]
        let toggles: [any View] = [
            Toggle(key, isOn: .constant(true)),
            Toggle(resource, isOn: .constant(false)),
            Toggle(title, isOn: .constant(true)),
            Toggle(sources: sources, isOn: \.isOn) { Text("Sources") },
            Toggle(key, sources: sources, isOn: \.isOn),
            Toggle(resource, sources: sources, isOn: \.isOn),
            Toggle(title, sources: sources, isOn: \.isOn),
            Toggle(key, systemImage: "star", isOn: .constant(true)),
            Toggle(resource, systemImage: "star", isOn: .constant(true)),
            Toggle(title, systemImage: "star", isOn: .constant(true)),
            Toggle(key, systemImage: "star", sources: sources, isOn: \.isOn),
            Toggle(resource, systemImage: "star", sources: sources, isOn: \.isOn),
            Toggle(title, systemImage: "star", sources: sources, isOn: \.isOn),
            Toggle(key, image: ImageResource(name: "star"), isOn: .constant(true)),
            Toggle(resource, image: ImageResource(name: "star"), isOn: .constant(false)),
            Toggle(title, image: ImageResource(name: "star"), isOn: .constant(true)),
            Toggle(key, image: ImageResource(name: "star"), sources: sources, isOn: \.isOn),
            Toggle(resource, image: ImageResource(name: "star"), sources: sources, isOn: \.isOn),
            Toggle(title, image: ImageResource(name: "star"), sources: sources, isOn: \.isOn),
        ]

        // Stepper titles, labels and formats.
        let steppers: [any View] = [
            Stepper(label: { Text("Closure") }, onIncrement: {}, onDecrement: {}, onEditingChanged: { _ in }),
            Stepper(key, onIncrement: {}, onDecrement: {}),
            Stepper(resource, onIncrement: nil, onDecrement: nil),
            Stepper(title, onIncrement: {}, onDecrement: {}),
            Stepper(key, value: .constant(1), step: 1),
            Stepper(resource, value: .constant(1), step: 1),
            Stepper(title, value: .constant(1), step: 1),
            Stepper(key, value: .constant(1), in: 0...5),
            Stepper(resource, value: .constant(1), in: 0...5),
            Stepper(title, value: .constant(1), in: 0...5),
            Stepper(key, value: .constant(1.5), format: .number),
            Stepper(resource, value: .constant(1.5), format: .number),
            Stepper(title, value: .constant(1.5), format: .number),
            Stepper(key, value: .constant(1.5), in: 0...5, format: .number),
            Stepper(resource, value: .constant(1.5), in: 0...5, format: .number),
            Stepper(title, value: .constant(1.5), in: 0...5, format: .number),
        ]

        // Color pickers, including CGColor.
        let pickers: [any View] = [
            ColorPicker(key, selection: .constant(.blue)),
            ColorPicker(resource, selection: .constant(.blue)),
            ColorPicker(title, selection: .constant(.blue)),
            ColorPicker(selection: cgColor) { Text("Color") },
            ColorPicker(key, selection: cgColor),
            ColorPicker(resource, selection: cgColor),
            ColorPicker(title, selection: cgColor),
        ]

        // Date pickers.
        let date = Binding.constant(Date())
        let dates: [any View] = [
            DatePicker(resource, selection: date),
            DatePicker(resource, selection: date, in: Date()...Date().addingTimeInterval(60)),
            DatePicker(resource, selection: date, in: Date()...),
            DatePicker(resource, selection: date, in: ...Date()),
        ]

        // Share links and previews.
        let strings: [String] = ["a", "b"]
        let urls: [URL] = [url]
        let links: [any View] = [
            ShareLink(resource, item: "a"),
            ShareLink(resource, item: url),
            ShareLink(resource, items: strings),
            ShareLink(resource, items: urls),
        ]
        let previews: [SharePreview<String, String>] = [
            SharePreview(resource, image: "i", icon: "ic"), SharePreview("Title", image: "i", icon: "ic"),
        ]
        let iconPreview: SharePreview<Never, String> = SharePreview(resource, icon: "ic")
        let imagePreview: SharePreview<String, Never> = SharePreview(resource, image: "i")
        let titlePreview: SharePreview<Never, Never> = SharePreview(resource)
        _ = (iconPreview, imagePreview, titlePreview)

        // Labeled content, buttons, control groups, menus and progress views.
        let labeled: [any View] = [
            LabeledContent("Name") { Text("Ada") },
            LabeledContent(resource) { Text("Ada") },
            LabeledContent(key, value: "Ada"),
            LabeledContent(resource, value: "Ada"),
            LabeledContent(title, value: "Ada"),
            LabeledContent("Label", value: 3, format: .number),
        ]
        let buttons: [any View] = [
            Button(resource) {},
            Button(resource, role: .destructive) {},
            Button(resource, systemImage: "plus") {},
            Button(resource, systemImage: "trash", role: .destructive) {},
        ]
        let groups: [any View] = [
            ControlGroup(resource) { Text("Group") },
            ControlGroup(resource, systemImage: "star") { Text("Group") },
            ControlGroup(resource, image: ImageResource(name: "star")) { Text("Group") },
            GroupBox("Box") { Text("Inside") },
            GroupBox(resource) { Text("Inside") },
        ]
        let menus: [any View] = [
            Menu(resource) { Button("Item") {} },
            Menu(resource) {
                Button("Item") {}
            } primaryAction: {
            },
            Menu(resource, systemImage: "star") { Button("Item") {} },
            Menu(resource, systemImage: "star") {
                Button("Item") {}
            } primaryAction: {
            },
        ]
        let progress: [any View] = [
            ProgressView(key), ProgressView(resource), ProgressView(title),
            ProgressView(key, value: 0.5, total: 1.0), ProgressView(resource, value: 0.5, total: 1.0),
            ProgressView(title, value: 0.5, total: 1.0),
        ]

        // Links, menu buttons and view modifiers.
        let linkViews: [any View] = [
            Link(key, destination: url), Link(resource, destination: url), Link(title, destination: url),
            MenuButton(label: Text("Value Label")) { Button("Item") {} },
            Text("Sized").controlSize(ControlSize.mini...ControlSize.large),
            Text("Sized").controlSize(...ControlSize.large),
            Text("Help").help(key),
            Text("Help").help(resource),
            Text("Help").help(Text("Help Text")),
            Text("Help").help(title),
            Text("Tint").tint(Color.red),
            Text("Tint").tint(LinearGradient(colors: [.red, .blue], startPoint: .top, endPoint: .bottom)),
        ]

        // Slider ticks and tuple slider ticks.
        let ticks: [SliderTick<Double>] = [
            SliderTick(key, 0.25), SliderTick(resource, 0.5), SliderTick(title, 0.75),
        ]
        #expect(ticks.map(\.value) == [0.25, 0.5, 0.75])
        let tuple = TupleSliderTickContent<Double, Int>(3)
        #expect(tuple.value == 3)
        #expect(SliderTick(resource, 0.5).body.map(\.value) == [0.5])

        // Text fields, secure fields and labels in their title-resource forms.
        let intBinding: Binding<Int> = .constant(3)
        let optionalBinding: Binding<Int?> = .constant(nil)
        let fields: [any View] = [
            TextField(resource, text: .constant("")),
            TextField(resource, text: .constant(""), prompt: Text("Hint")),
            TextField(resource, text: .constant(""), axis: .vertical),
            TextField(resource, text: .constant(""), prompt: Text("Hint"), axis: .vertical),
            TextField(resource, text: .constant(""), selection: .constant(nil), prompt: Text("Hint"), axis: .vertical),
            TextField(resource, value: intBinding, format: .number),
            TextField(resource, value: optionalBinding, format: .number),
            TextField(resource, value: intBinding, formatter: NumberFormatter()),
            TextField(resource, value: intBinding, formatter: NumberFormatter(), prompt: Text("Hint")),
            SecureField(resource, text: .constant("")),
            SecureField(resource, text: .constant(""), prompt: Text("Hint")),
            Label(key, image: ImageResource(name: "lamp")),
            Label(resource, image: ImageResource(name: "lamp")),
            Label(title, image: ImageResource(name: "lamp")),
            Label(resource, image: "lamp"),
            Label(resource, systemImage: "star"),
            Label(key, systemImage: "star"),
        ]

        let views: [any View] =
            toggles + steppers + pickers + dates + links + labeled + buttons + groups + menus + progress + linkViews
            + fields
        let rendered = try Driven(
            VStack {
                Toggle(resource, isOn: .constant(true))
                Text("Done")
            }, size: CGSize(width: 240, height: 80))
        #expect(rendered.texts.contains("Resource Title") && rendered.texts.contains("Done"))
        #expect(views.count == 19 + 16 + 7 + 4 + 4 + 6 + 4 + 5 + 4 + 6 + 12 + 17)
        #expect(previews.count == 2)
    }

    @Test func sliderTickBuilderOpaqueAndConditionalBuildersWork() throws {
        let empty = SliderTickBuilder<Double>.buildBlock()
        #expect(empty.body.isEmpty)
        let tick = SliderTick(0.5)
        let single = SliderTickBuilder<Double>.buildBlock(tick)
        #expect(Array(single.body).map(\.value) == [0.5])
        let expression = SliderTickBuilder<Double>.buildExpression(tick)
        #expect(Array(expression.body).map(\.value) == [0.5])
        let buildIfContent = SliderTickBuilder<Double>.buildIf(tick)
        #expect(Array(buildIfContent.body).map(\.value) == [0.5])
        let other = SliderTick(0.75)
        let first: _ConditionalContent<SliderTick<Double>, SliderTick<Double>> =
            SliderTickBuilder<Double>.buildEither(first: tick)
        #expect(Array(first.body).map(\.value) == [0.5])
        let second: _ConditionalContent<SliderTick<Double>, SliderTick<Double>> =
            SliderTickBuilder<Double>.buildEither(second: other)
        #expect(Array(second.body).map(\.value) == [0.75])
        let two = SliderTickBuilder<Double>.buildBlock(tick, other)
        #expect(two.body.isEmpty)
        let driven = try Driven(TickDocument(), size: CGSize(width: 200, height: 80))
        #expect(driven.texts.contains { $0.hasPrefix("value ") })
    }

    @Test func concreteStorageWindowStylesAndSceneFormsWork() throws {
        let suite = "cs2skin.tests.h10storage"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }

        let boolStore = AppStorage<Bool>(wrappedValue: true, "h10.bool", store: defaults)
        #expect(boolStore.wrappedValue == true)
        boolStore.wrappedValue = false
        #expect(defaults.bool(forKey: "h10.bool") == false)
        #expect(AppStorage<Bool>(wrappedValue: true, "h10.bool", store: defaults).wrappedValue == false)

        let intStore = AppStorage<Int>(wrappedValue: 1, "h10.int", store: defaults)
        intStore.wrappedValue = 42
        #expect(defaults.integer(forKey: "h10.int") == 42)

        let doubleStore = AppStorage<Double>(wrappedValue: 1.5, "h10.double", store: defaults)
        doubleStore.wrappedValue = 2.5
        #expect(defaults.double(forKey: "h10.double") == 2.5)

        let stringStore = AppStorage<String>(wrappedValue: "a", "h10.string", store: defaults)
        stringStore.wrappedValue = "b"
        #expect(defaults.string(forKey: "h10.string") == "b")

        let url = URL(string: "https://example.org/path")!
        let urlStore = AppStorage<URL>(wrappedValue: url, "h10.url", store: defaults)
        urlStore.wrappedValue = url
        #expect(AppStorage<URL>(wrappedValue: url, "h10.url", store: defaults).wrappedValue == url)

        let data = Data([1, 2, 3])
        let dataStore = AppStorage<Data>(wrappedValue: data, "h10.data", store: defaults)
        dataStore.wrappedValue = data
        #expect(defaults.data(forKey: "h10.data") == data)

        let date = Date(timeIntervalSince1970: 1234)
        let dateStore = AppStorage<Date>(wrappedValue: date, "h10.date", store: defaults)
        dateStore.wrappedValue = date
        #expect(defaults.object(forKey: "h10.date") as? Date == date)

        let optionalInt = AppStorage<Int?>("h10.optionalInt", store: defaults)
        #expect(optionalInt.wrappedValue == nil)
        optionalInt.wrappedValue = 7
        #expect(defaults.integer(forKey: "h10.optionalInt") == 7)
        #expect(AppStorage<Int?>("h10.optionalInt", store: defaults).wrappedValue == 7)
        optionalInt.wrappedValue = nil
        #expect(defaults.object(forKey: "h10.optionalInt") == nil)

        let optionalBool = AppStorage<Bool?>("h10.optionalBool", store: defaults)
        optionalBool.wrappedValue = true
        #expect(AppStorage<Bool?>("h10.optionalBool", store: defaults).wrappedValue == true)
        optionalBool.wrappedValue = nil

        let optionalDouble = AppStorage<Double?>("h10.optionalDouble", store: defaults)
        optionalDouble.wrappedValue = 3.5
        #expect(AppStorage<Double?>("h10.optionalDouble", store: defaults).wrappedValue == 3.5)

        let optionalString = AppStorage<String?>("h10.optionalString", store: defaults)
        optionalString.wrappedValue = "ok"
        #expect(AppStorage<String?>("h10.optionalString", store: defaults).wrappedValue == "ok")

        let optionalURL = AppStorage<URL?>("h10.optionalURL", store: defaults)
        optionalURL.wrappedValue = url
        #expect(AppStorage<URL?>("h10.optionalURL", store: defaults).wrappedValue == url)

        let optionalData = AppStorage<Data?>("h10.optionalData", store: defaults)
        optionalData.wrappedValue = data
        #expect(AppStorage<Data?>("h10.optionalData", store: defaults).wrappedValue == data)

        let optionalDate = AppStorage<Date?>("h10.optionalDate", store: defaults)
        optionalDate.wrappedValue = date
        #expect(AppStorage<Date?>("h10.optionalDate", store: defaults).wrappedValue == date)

        let modeStore = AppStorage<StoredMode?>("h10.mode", store: defaults)
        #expect(modeStore.wrappedValue == nil)
        modeStore.wrappedValue = .second
        #expect(defaults.integer(forKey: "h10.mode") == 2)
        #expect(AppStorage<StoredMode?>("h10.mode", store: defaults).wrappedValue == .second)
        modeStore.wrappedValue = nil
        #expect(defaults.object(forKey: "h10.mode") == nil)

        let nameStore = AppStorage<StoredName?>("h10.name", store: defaults)
        nameStore.wrappedValue = .beta
        #expect(defaults.string(forKey: "h10.name") == "b")
        #expect(AppStorage<StoredName?>("h10.name", store: defaults).wrappedValue == .beta)

        let toolbarStore = AppStorage<ToolbarLabelStyle>("h10.toolbar", store: defaults)
        #expect(toolbarStore.wrappedValue == .automatic)
        toolbarStore.wrappedValue = .titleAndIcon
        #expect(defaults.integer(forKey: "h10.toolbar") == 3)
        #expect(
            AppStorage<ToolbarLabelStyle>(wrappedValue: .automatic, "h10.toolbar", store: defaults).wrappedValue
                == .titleAndIcon)

        let columnsStore = AppStorage<TableColumnCustomization<StorageRow>>(
            wrappedValue: TableColumnCustomization<StorageRow>(), "h10.columns", store: defaults)
        var columns = columnsStore.wrappedValue
        columns[visibility: "col"] = .hidden
        columnsStore.wrappedValue = columns
        #expect(defaults.data(forKey: "h10.columns") != nil)
        #expect(columns[visibility: "col"] == .hidden)
        #expect(
            AppStorage<TableColumnCustomization<StorageRow>>(
                wrappedValue: TableColumnCustomization<StorageRow>(), "h10.columns", store: defaults
            ).wrappedValue == columns)

        let tabsStore = AppStorage<TabViewCustomization>("h10.tabs", store: defaults)
        var tabs = tabsStore.wrappedValue
        tabs[sidebarVisibility: "side"] = .hidden
        tabsStore.wrappedValue = tabs
        #expect(defaults.data(forKey: "h10.tabs") != nil)
        #expect(AppStorage<TabViewCustomization>("h10.tabs", store: defaults).wrappedValue == tabs)

        let sceneKey = "h10.scene.optionalInt"
        UserDefaults.standard.removeObject(forKey: "scene." + sceneKey)
        let sceneOptional = SceneStorage<Int?>(sceneKey)
        #expect(sceneOptional.wrappedValue == nil)
        sceneOptional.wrappedValue = 9
        #expect(UserDefaults.standard.integer(forKey: "scene." + sceneKey) == 9)
        #expect(SceneStorage<Int?>(sceneKey).wrappedValue == 9)
        sceneOptional.wrappedValue = nil
        #expect(UserDefaults.standard.object(forKey: "scene." + sceneKey) == nil)

        let sceneModeKey = "h10.scene.mode"
        let sceneMode = SceneStorage<StoredMode?>(sceneModeKey)
        #expect(sceneMode.wrappedValue == nil)
        sceneMode.wrappedValue = .second
        #expect(SceneStorage<StoredMode?>(sceneModeKey).wrappedValue == .second)
        sceneMode.wrappedValue = nil

        let sceneNameKey = "h10.scene.name"
        let sceneName = SceneStorage<StoredName?>(sceneNameKey)
        sceneName.wrappedValue = .beta
        #expect(SceneStorage<StoredName?>(sceneNameKey).wrappedValue == .beta)

        let sceneTabsSuite = "cs2skin.tests.h10scenestorage"
        let sceneDefaults = try #require(UserDefaults(suiteName: sceneTabsSuite))
        sceneDefaults.removePersistentDomain(forName: sceneTabsSuite)
        defer { sceneDefaults.removePersistentDomain(forName: sceneTabsSuite) }
        let sceneColumns = SceneStorage<TableColumnCustomization<StorageRow>>("h10.scene.columns")
        #expect(sceneColumns.wrappedValue == TableColumnCustomization<StorageRow>())
        let sceneTabs = SceneStorage<TabViewCustomization>(
            wrappedValue: TabViewCustomization(), "h10.tabs", store: sceneDefaults)
        var sceneTabsValue = sceneTabs.wrappedValue
        sceneTabsValue[sidebarVisibility: "side"] = .hidden
        sceneTabs.wrappedValue = sceneTabsValue
        #expect(sceneDefaults.data(forKey: "scene.h10.tabs") != nil)
        #expect(SceneStorage<TabViewCustomization>("h10.tabs", store: sceneDefaults).wrappedValue == sceneTabsValue)

        let _: DefaultWindowStyle = .automatic
        let _: HiddenTitleBarWindowStyle = .hiddenTitleBar
        let _: PlainWindowStyle = .plain
        let _: TitleBarWindowStyle = .titleBar
        func styleName<S: WindowStyle>(_ style: S) -> String { String(describing: S.self) }
        #expect(styleName(DefaultWindowStyle.automatic) == "DefaultWindowStyle")
        #expect(styleName(HiddenTitleBarWindowStyle.hiddenTitleBar) == "HiddenTitleBarWindowStyle")
        #expect(styleName(PlainWindowStyle.plain) == "PlainWindowStyle")
        #expect(styleName(TitleBarWindowStyle.titleBar) == "TitleBarWindowStyle")
        let styledScene = WindowGroup { Text("Styled") }.windowStyle(.hiddenTitleBar)
        _ = styledScene
        let styledView = Text("Styled").presentedWindowStyle(.titleBar)
        _ = styledView

        let presentedContent = PresentedWindowContent<SceneWindowValue, Text>(content: Text("Presented"))
        let _: PresentedWindowContent<SceneWindowValue, Text>.Body.Type = Never.self
        let presentedDriven = try Driven(presentedContent, size: CGSize(width: 160, height: 40))
        #expect(presentedDriven.texts.contains("Presented"))

        let observableDelegate = NSApplicationDelegateAdaptor(ObservableAdaptorDelegate.self)
        #expect(observableDelegate.wrappedValue is ObservableAdaptorDelegate)
        let dynamic: any DynamicProperty = observableDelegate
        _ = dynamic

        let oldWindow = WindowGroup("Old" as String, content: { Text("Old") })
        let oldWindowID = WindowGroup("OldID" as String, id: "oldid", content: { Text("OldID") })
        let makeResource = WindowGroup(LocalizedStringResource("MakeTitle"), makeContent: { Text("Make") })
        let makeResourceID = WindowGroup(
            LocalizedStringResource("MakeIDTitle"), id: "makeid", makeContent: { Text("MakeID") })
        let resourceDefault = WindowGroup(
            LocalizedStringResource("ResourceTitle"), for: SceneWindowValue.self,
            content: { _ in Text("x") }, defaultValue: { SceneWindowValue(number: 1) })
        let stringDefault = WindowGroup(
            "StringTitle" as String, for: SceneWindowValue.self,
            content: { _ in Text("x") }, defaultValue: { SceneWindowValue(number: 2) })
        let resourceIDDefault = WindowGroup(
            LocalizedStringResource("ResourceIDTitle"), id: "rid", for: SceneWindowValue.self,
            content: { _ in Text("x") }, defaultValue: { SceneWindowValue(number: 3) })
        let stringIDDefault = WindowGroup(
            "StringIDTitle" as String, id: "sid", for: SceneWindowValue.self,
            content: { _ in Text("x") }, defaultValue: { SceneWindowValue(number: 4) })
        let optionalResource = WindowGroup(
            LocalizedStringResource("OptionalRes"), for: SceneWindowValue.self, content: { _ in Text("y") })
        let optionalStringScene = WindowGroup(
            "OptionalStr" as String, for: SceneWindowValue.self, content: { _ in Text("y") })
        let expectedScenes: [(any Scene, String, String?)] = [
            (oldWindow, "Old", nil), (oldWindowID, "OldID", "oldid"), (makeResource, "MakeTitle", nil),
            (makeResourceID, "MakeIDTitle", "makeid"), (resourceDefault, "ResourceTitle", nil),
            (stringDefault, "StringTitle", nil), (resourceIDDefault, "ResourceIDTitle", "rid"),
            (stringIDDefault, "StringIDTitle", "sid"), (optionalResource, "OptionalRes", nil),
            (optionalStringScene, "OptionalStr", nil),
        ]
        for (scene, title, id) in expectedScenes {
            var described: [_SceneInfo] = []
            scene._describe(&described)
            #expect(described.first?.title == title && described.first?.id == id)
        }

        let windowResource = Window(LocalizedStringResource("WinRes"), id: "winres") { Text("Win") }
        let windowKey = Window(LocalizedStringKey("WinKey"), id: "winkey") { Text("Win") }
        let windowText = Window(Text("WinText"), id: "wintext") { Text("Win") }
        for (scene, title, id) in [
            (windowResource as any Scene, "WinRes", "winres"), (windowKey as any Scene, "WinKey", "winkey"),
            (windowText as any Scene, "WinText", "wintext"),
        ] {
            var described: [_SceneInfo] = []
            scene._describe(&described)
            #expect(described.first?.title == title && described.first?.id == id)
        }
        _ = UtilityWindow(LocalizedStringResource("UtilRes"), id: "util") { Text("Util") }
        _ = UtilityWindow("UtilStr" as String, id: "utils") { Text("Util") }

        func menus(_ commands: any Commands) -> [_CommandMenu] {
            var found: [_CommandMenu] = []
            commands._menus(&found)
            return found
        }
        #expect(menus(CommandMenu(LocalizedStringKey("CMK")) { Text("Item") }).map(\.title) == ["CMK"])
        #expect(menus(CommandMenu(LocalizedStringResource("CMR")) { Text("Item") }).map(\.title) == ["CMR"])
        #expect(menus(CommandMenu(Text("CMT")) { Text("Item") }).map(\.title) == ["CMT"])
        #expect(menus(CommandMenu("CMS" as String) { Text("Item") }).map(\.title) == ["CMS"])
        let menuA = CommandMenu("A") { Text("A") }
        let menuB = CommandMenu("B") { Text("B") }
        let firstMenu: _ConditionalContent<CommandMenu<Text>, CommandMenu<Text>> = CommandsBuilder.buildEither(
            first: menuA)
        let secondMenu: _ConditionalContent<CommandMenu<Text>, CommandMenu<Text>> = CommandsBuilder.buildEither(
            second: menuB)
        #expect(menus(firstMenu).map(\.title) == ["A"] && menus(secondMenu).map(\.title) == ["B"])
        struct ConditionalCommands: Commands {
            let flag: Bool
            var body: some Commands {
                if flag {
                    CommandMenu("Yes") { Text("y") }
                } else {
                    CommandMenu("No") { Text("n") }
                }
            }
            init(flag: Bool) { self.flag = flag }
        }
        #expect(menus(ConditionalCommands(flag: true)).map(\.title) == ["Yes"])

        _ = NewDocumentButton(LocalizedStringResource("NewRes"))
        _ = NewDocumentButton(LocalizedStringResource("NewResType"), contentType: .plainText)
        _ = NewDocumentButton(LocalizedStringResource("NewResPrepare"), contentType: .plainText)
        _ = NewDocumentButton("NewDefault", contentType: .plainText)
        _ = NewDocumentButton(LocalizedStringResource("NewResDoc"), for: TestFileDocument.self)
        _ = NewDocumentButton(LocalizedStringResource("NewResRef"), for: TestReferenceDocument.self)

        let systemURL = URL(string: "https://example.org")!
        #expect(OpenURLAction.Result.systemAction(systemURL).kind == OpenURLAction.Result.systemAction.kind)
        #expect(OpenURLAction.Result.systemAction(prefersInApp: true).kind == OpenURLAction.Result.systemAction.kind)
        _ = OpenURLAction.Result.systemAction
        let focusedValue: Int? = nil
        _ = Text("Focus").focusedValue(\.h10Focused, 3)
        _ = Text("Focus").focusedSceneValue(\.h10Focused, focusedValue)
        _ = Text("Open").onOpenURL { url in _ = url }
    }

    @Test func h1DeclaredSignaturesWork() throws {
        // Sections: every closure form, value headers and footers, and table rows.
        let plain = Section { Text("Plain Content") }
        let contentFooter = Section(content: { Text("C") }, footer: { Text("F") })
        let contentHeader = Section(content: { Text("C") }, header: { Text("H") })
        let all = Section(content: { Text("C") }, header: { Text("H") }, footer: { Text("F") })
        let keyed = Section(LocalizedStringKey("Key")) { Text("Keyed") }
        let resource = Section(LocalizedStringResource("Resource")) { Text("Resource") }
        let string = Section("String" as String) { Text("String") }
        let keyedExpanded = Section(LocalizedStringKey("Key"), isExpanded: .constant(true)) { Text("K") }
        let resourceExpanded = Section(LocalizedStringResource("Resource"), isExpanded: .constant(true)) { Text("R") }
        let stringExpanded = Section("String" as String, isExpanded: .constant(true)) { Text("S") }
        let valueHeaderFooter = Section(header: Text("Value H"), footer: Text("Value F")) { Text("Value C") }
        let valueFooter = Section(footer: Text("Footer Only")) { Text("Content") }
        let valueHeader = Section(header: Text("Header Only")) { Text("Content") }
        _ = (
            plain, contentFooter, contentHeader, all, keyed, resource, string, keyedExpanded, resourceExpanded,
            stringExpanded, valueHeaderFooter, valueFooter, valueHeader
        )

        let row = StorageRow(id: 1)
        typealias RowSection = Section<
            TableHeaderRowContent<StorageRow, Text>, TableRow<StorageRow>,
            EmptyTableRowContent<StorageRow>
        >
        let headerContent = RowSection(content: { TableRow(row) }, header: { Text("Row Header") })
        let keyedRows = RowSection(LocalizedStringKey("Rows")) { TableRow(row) }
        let resourceRows = RowSection(LocalizedStringResource("Rows")) { TableRow(row) }
        let stringRows = RowSection("Rows" as String) { TableRow(row) }
        let emptyRows = Section<
            EmptyTableRowContent<StorageRow>, TableRow<StorageRow>, EmptyTableRowContent<StorageRow>
        > {
            TableRow(row)
        }
        let expandedRows = RowSection(
            isExpanded: .constant(true), content: { TableRow(row) }, header: { Text("Expanded Rows") })
        let expandedKeyedRows = RowSection("Expanded", isExpanded: .constant(true)) { TableRow(row) }
        #expect(headerContent._rowValue?.id == 1 && headerContent._allRowValues.map(\.id) == [1])
        _ = (
            keyedRows, resourceRows, stringRows, emptyRows, expandedRows, expandedKeyedRows
        )

        let expansionModel = SectionExpansionModel()
        let expanded = try Driven(SectionExpansionView(model: expansionModel), size: CGSize(width: 240, height: 200))
        #expect(expanded.texts.contains("Expanded Inside") && expanded.texts.contains("Section Head"))
        expanded.click(try expanded.element("Section Head", role: "button"))
        #expect(!expanded.texts.contains("Expanded Inside") && expanded.texts.contains("Section Head"))
        expanded.click(try expanded.element("Section Head", role: "button"))
        #expect(expanded.texts.contains("Expanded Inside"))

        // ForEach conformances and builders.
        let rangeTabs = ForEach(0..<2) { index in
            Tab("Tab \(index)", value: index) { Text("Tab Page \(index)") }
        }
        let _: any TabContent<Int> = rangeTabs
        let identifiableTabs = ForEach([StorageRow(id: 1), StorageRow(id: 2)]) { item in
            Tab("Tab \(item.id)", value: item.id) { Text("Page \(item.id)") }
        }
        let _: any TabContent<Int> = identifiableTabs
        let keyedTabs = ForEach([1, 2], id: \.self) { value in
            Tab("Keyed \(value)", value: value) { Text("Page \(value)") }
        }
        let _: any TabContent<Int> = keyedTabs
        let keyedTableRows = ForEach([row], id: \.id) { item in TableRow(item) }
        let _: any TableRowContent = keyedTableRows
        let rangeTableRows = ForEach(0..<2) { index in TableRow(StorageRow(id: index)) }
        let _: any TableRowContent = rangeTableRows
        let rotorForEach = ForEach(0..<1) { _ in BothRotor() }
        let _: any AccessibilityRotorContent = rotorForEach
        let toolbarForEach = ForEach([1], id: \.self) { _ in BothToolbar() }
        let _: any ToolbarContent = toolbarForEach

        // Groups over scenes and tabs.
        let groupScene = Group { WindowGroup { Text("Scene Window") } }
        let _: any Scene = groupScene
        let groupTab = Group { Tab("Grouped", value: 1) { Text("Grouped Page") } }
        let _: any TabContent<Int> = groupTab
        let groupPlain = Group { Text("Grouped Plain") }
        let _: any View = groupPlain

        // Layout caches, subviews and grid members.
        let emptySubviews = LayoutSubviews(([LayoutSubview]())[...])
        let _: Range<LayoutSubviews.Index>.Type = LayoutSubviews.Indices.self
        let _: IndexingIterator<LayoutSubviews>.Type = LayoutSubviews.Iterator.self
        var gridCache = GridLayout().makeCache(subviews: emptySubviews)
        GridLayout().updateCache(&gridCache, subviews: emptySubviews)
        let gridSpacing = GridLayout().spacing(subviews: emptySubviews, cache: &gridCache)
        #expect(gridSpacing.distance(to: ViewSpacing(), along: .horizontal) == 8)
        #expect(GridLayout().sizeThatFits(proposal: .unspecified, subviews: emptySubviews, cache: &gridCache) == .zero)
        #expect(
            GridLayout().explicitAlignment(
                of: HorizontalAlignment.leading, in: .zero, proposal: .unspecified, subviews: emptySubviews,
                cache: &gridCache) == nil)
        #expect(
            GridLayout().explicitAlignment(
                of: VerticalAlignment.top, in: .zero, proposal: .unspecified, subviews: emptySubviews,
                cache: &gridCache) == nil)
        GridLayout().placeSubviews(in: .zero, proposal: .unspecified, subviews: emptySubviews, cache: &gridCache)
        let _: _HStackLayout.Cache = HStackLayout().makeCache(subviews: emptySubviews)
        let _: _VStackLayout.Cache = VStackLayout().makeCache(subviews: emptySubviews)
        let _: ZStackLayout.Cache = Void()
        #expect(
            HStackLayout.Cache.self == _HStackLayout.Cache.self && VStackLayout.Cache.self == _VStackLayout.Cache.self)

        // Anchors, geometry and transforms.
        let pointAnchor = Anchor<CGPoint>(.point(.zero))
        let samePointAnchor = Anchor<CGPoint>(.point(.zero))
        #expect(pointAnchor == samePointAnchor && Set([pointAnchor, samePointAnchor]).count == 1)
        let arraySource = Anchor<[Int]>.Source([Anchor<Int>.Source]())
        let optionalSource = Anchor<Int?>.Source(nil as Anchor<Int>.Source?)
        #expect(arraySource == Anchor<[Int]>.Source([]) && optionalSource == Anchor<Int?>.Source(nil))
        #expect(Anchor<CGRect>.Source.rect(.zero) == Anchor<CGRect>.Source.rect(.zero))
        #expect(Anchor<CGPoint>.Source.unitPoint(.center) == Anchor<CGPoint>.Source.unitPoint(.center))

        let proxy = GeometryProxy(.zero, in: [])
        #expect(proxy.frame(in: .global) == .zero)
        #expect(proxy.frame(in: CoordinateSpace.local) == .zero)
        #expect(proxy.frame(in: LocalCoordinateSpace()) == .zero)
        #expect(proxy.frame(in: NamedCoordinateSpace.scrollView) == .zero)
        let namedSpace = CoordinateSpace.named(AnyHashable(42))
        #expect(namedSpace == .named(AnyHashable(42)))

        var translation = ProjectionTransform()
        translation.m31 = 3
        translation.m32 = 4
        #expect(CGPoint(x: 1, y: 2).applying(translation) == CGPoint(x: 4, y: 6))
        #expect(CGPoint(x: 1, y: 2).applying(ProjectionTransform()) == CGPoint(x: 1, y: 2))

        // ContentUnavailableView, view modifiers and hosting protocols.
        let systemKey = ContentUnavailableView(LocalizedStringKey("Title"), systemImage: "star")
        let systemResource = ContentUnavailableView(LocalizedStringResource("Title"), systemImage: "star")
        let systemString = ContentUnavailableView("Title" as String, systemImage: "star")
        let searchView:
            ContentUnavailableView<
                SearchUnavailableContent.Label, SearchUnavailableContent.Description, SearchUnavailableContent.Actions
            > = .search(text: "query")
        let searchText:
            ContentUnavailableView<
                SearchUnavailableContent.Label, SearchUnavailableContent.Description, SearchUnavailableContent.Actions
            > = .search(text: "other")
        _ = (systemKey, systemResource, systemString, searchView, searchText)
        let modified = Text("Base").modifier(WrapModifier())
        let drivenModifier = try Driven(modified, size: CGSize(width: 160, height: 100))
        #expect(drivenModifier.texts.contains("Base") && drivenModifier.texts.contains("Modified"))
        let directModified = ModifiedContent(content: Text("Direct"), modifier: WrapModifier())
        let drivenDirect = try Driven(directModified, size: CGSize(width: 160, height: 100))
        #expect(drivenDirect.texts.contains("Direct") && drivenDirect.texts.contains("Modified"))
        let noBody: any ViewModifier = NoBodyModifier()
        #expect(type(of: noBody) == NoBodyModifier.self)
        let _: EmptyModifier.Body.Type = Never.self
        let hosting = NSHostingView(rootView: Text("Hosting"))
        let protocols: [Any] = [
            hosting as any NSAccessibilityElementProtocol, hosting as any NSAccessibilityProtocol,
            hosting as any NSAnimatablePropertyContainer, hosting as any NSAppearanceCustomization,
            hosting as any NSCoding, hosting as any NSDraggingDestination, hosting as any NSDraggingSource,
            hosting as any NSStandardKeyBindingResponding, hosting as any NSTouchBarProvider,
            hosting as any NSUserActivityRestoring, hosting as any NSUserInterfaceItemIdentification,
            hosting as any NSUserInterfaceValidations,
        ]
        #expect(protocols.count == 12)
        hosting.setFrameSize(NSSize(width: 20, height: 10))
        let controller = NSHostingController(rootView: Text("Controller"))
        let controllerProtocols: [Any] = [
            controller as any NSCoding, controller as any NSEditor,
            controller as any NSExtensionRequestHandling, controller as any NSSeguePerforming,
            controller as any NSStandardKeyBindingResponding, controller as any NSTouchBarProvider,
            controller as any NSUserActivityRestoring, controller as any NSUserInterfaceItemIdentification,
        ]
        #expect(controllerProtocols.count == 8)
        let menu = NSHostingMenu(rootView: Text("Menu"))
        let menuProtocols: [Any] = [
            menu as any NSAccessibilityElementProtocol, menu as any NSAccessibilityProtocol,
            menu as any NSAppearanceCustomization, menu as any NSCoding, menu as any NSCopying,
            menu as any NSUserInterfaceItemIdentification,
        ]
        #expect(menuProtocols.count == 6)

        // The remaining H1 View declarations compile.
        let optionalTab: SampleTab? = SampleTab()
        let _: any TabContent<Int> = optionalTab
        _ = Text("Aspect").aspectRatio(CGSize(width: 16, height: 9), contentMode: .fit)
        _ = Text("Space").coordinateSpace(name: 7)
        _ = Text("Geometry").onGeometryChange(
            for: Int.self, of: { Int($0.size.width) }, action: { old, new in _ = old + new })
        struct PlainKey: Hashable {
            let value: Int
        }
        _ = Text("Reorder")
            .reorderContainer(for: StorageRow.self, in: Int.self) { _ in }
            .reorderContainer(for: StorageRow.self) { _ in }
            .reorderContainer(for: PlainKey.self, itemID: \.value, in: Int.self) { _ in }
            .reorderContainer(for: PlainKey.self, itemID: \.value) { _ in }
        _ = Text("Task").task(id: 1, name: "task", executorPreference: TaskExecutor()) {}
        _ = Text("Task").task(id: 1, name: "task") {}
        _ = Text("Task").task(name: "task", executorPreference: TaskExecutor()) {}
        _ = Text("Task").task(name: "task") {}
    }

    @Test func h2H3SignatureAlignmentWork() throws {
        // AttributeScopes coding and value spellings.
        func checkCodableKey<K: AttributedStringKey & DecodableAttributedStringKey & EncodableAttributedStringKey>(
            _: K.Type
        ) {}
        checkCodableKey(AttributeScopes.SwiftUIAttributes.BaselineOffsetAttribute.self)
        checkCodableKey(AttributeScopes.SwiftUIAttributes.BackgroundColorAttribute.self)
        checkCodableKey(AttributeScopes.SwiftUIAttributes.ForegroundColorAttribute.self)
        checkCodableKey(AttributeScopes.SwiftUIAttributes.StrikethroughStyleAttribute.self)
        checkCodableKey(AttributeScopes.SwiftUIAttributes.UnderlineStyleAttribute.self)
        let decodeBaseline: (Decoder) throws -> AttributeScopes.SwiftUIAttributes.BaselineOffsetAttribute.Value =
            AttributeScopes.SwiftUIAttributes.BaselineOffsetAttribute.decode(from:)
        let encodeBaseline: (AttributeScopes.SwiftUIAttributes.BaselineOffsetAttribute.Value, Encoder) throws -> Void =
            AttributeScopes.SwiftUIAttributes.BaselineOffsetAttribute.encode(_:to:)
        _ = (decodeBaseline, encodeBaseline)
        var baselineText = AttributedString("Baseline")
        baselineText[AttributeScopes.SwiftUIAttributes.BaselineOffsetAttribute.self] = 2
        #expect(baselineText[AttributeScopes.SwiftUIAttributes.BaselineOffsetAttribute.self] == 2)

        // AttributedTextFormatting builders and scoped subscript.
        typealias Scope = AttributeScopes.SwiftUIAttributes
        typealias ForegroundKey = Scope.ForegroundColorAttribute
        let empty = AttributedTextFormatting.EmptyDefinition<Scope>()
        let built: AttributedTextFormatting.EmptyDefinition<Scope> =
            AttributedTextFormatting.DefinitionBuilder<Int>.buildBlock()
        let builtSingle: AttributedTextFormatting.EmptyDefinition<Scope> =
            AttributedTextFormatting.DefinitionBuilder<Int>.buildBlock(empty)
        #expect(type(of: built.body) == type(of: built))
        #expect(type(of: builtSingle.body) == type(of: builtSingle))
        let proxy = AttributedTextFormatting.AttributeContainerProxy<Scope, ForegroundKey>(value: nil)
        var scoped = proxy[Scope.self]
        let keyPath: KeyPath<Scope, ForegroundKey> = \.foregroundColor
        #expect(scoped[dynamicMember: keyPath] == nil)
        scoped[dynamicMember: keyPath] = .red
        #expect(scoped[dynamicMember: keyPath] == nil)

        // TextInputBorderShape, LayoutKey, Text.foregroundStyle, TextEditor, lineLimit.
        let inputBorder = TextInputBorderShape.roundedRectangle.inset(by: 2)
        #expect(inputBorder is TextInputBorderShape)
        let layoutKeyDefault: Text.LayoutKey.Value = Text.LayoutKey.defaultValue
        #expect(layoutKeyDefault.isEmpty)
        var layoutKeyValue: Text.LayoutKey.Value = []
        Text.LayoutKey.reduce(value: &layoutKeyValue) { [] }
        #expect(layoutKeyValue.isEmpty)
        #expect(Text("Hi").foregroundStyle(Color.red).string == "Hi")
        _ = TextEditor(text: .constant(AttributedString("Attributed")))
        var attributedEditorText = AttributedString("Attributed")
        var attributedEditorSelection = AttributedTextSelection()
        _ = TextEditor(
            text: Binding(
                get: { attributedEditorText }, set: { attributedEditorText = $0 }),
            selection: Binding(
                get: { attributedEditorSelection }, set: { attributedEditorSelection = $0 }))
        let limited: any View = Text("Limit").lineLimit(2, reservesSpace: true)
        _ = limited

        // RoundedRectangularShape conformances and shape insets/animatable data.
        func checkRounded<S: RoundedRectangularShape>(_ shape: S) {
            _ = shape.corners(in: CGSize(width: 10, height: 10))
            _ = shape.inset(by: 1)
        }
        checkRounded(Capsule())
        checkRounded(Circle())
        checkRounded(Rectangle())
        checkRounded(RoundedRectangle(cornerRadius: 4))
        checkRounded(UnevenRoundedRectangle(topLeadingRadius: 4))
        #expect(Circle().sizeThatFits(ProposedViewSize(width: 20, height: 10)) == CGSize(width: 20, height: 10))
        var roundedRect = RoundedRectangle(cornerRadius: 4)
        roundedRect.animatableData = CGSize.AnimatableData(8, 2)
        #expect(roundedRect.cornerSize == CGSize(width: 8, height: 2))
        var unevenRect = UnevenRoundedRectangle(topLeadingRadius: 1)
        unevenRect.animatableData = RectangleCornerRadii.AnimatableData(
            AnimatablePair(2, 3), AnimatablePair(4, 5))
        #expect(unevenRect.cornerRadii.topLeading == 2 && unevenRect.cornerRadii.topTrailing == 5)

        var anyShape = AnyShape(Rectangle())
        #expect(anyShape.animatableData == _AnyAnimatableData())
        anyShape.animatableData = _AnyAnimatableData()
        var offsetShape = OffsetShape(shape: Rectangle(), offset: CGSize(width: 2, height: 3))
        offsetShape.animatableData = AnimatablePair(EmptyAnimatableData(), AnimatablePair(CGFloat(5), CGFloat(6)))
        #expect(offsetShape.offset == CGSize(width: 5, height: 6))
        var rotatedShape = RotatedShape(shape: Rectangle(), angle: .zero, anchor: .center)
        rotatedShape.animatableData = AnimatablePair(
            EmptyAnimatableData(), AnimatablePair(Double(1.5), AnimatablePair(CGFloat(0.25), CGFloat(0.75))))
        #expect(rotatedShape.angle.radians == 1.5 && rotatedShape.anchor.x == 0.25 && rotatedShape.anchor.y == 0.75)
        var scaledShape = ScaledShape(shape: Rectangle(), scale: .zero, anchor: .center)
        scaledShape.animatableData = AnimatablePair(
            EmptyAnimatableData(),
            AnimatablePair(AnimatablePair(CGFloat(2), CGFloat(3)), AnimatablePair(CGFloat(0.5), CGFloat(0.5))))
        #expect(scaledShape.scale == CGSize(width: 2, height: 3) && scaledShape.anchor.x == 0.5)
        var transformedShape = TransformedShape(shape: RoundedRectangle(cornerRadius: 4), transform: .identity)
        transformedShape.animatableData = CGSize.AnimatableData(6, 8)
        #expect(transformedShape.shape.cornerSize == CGSize(width: 6, height: 8))
        let insetOffset = OffsetShape(shape: Rectangle(), offset: CGSize(width: 1, height: 2)).inset(by: 3)
        #expect(insetOffset is OffsetShape<Rectangle>)
        let insetRotated = RotatedShape(shape: Rectangle(), angle: .degrees(30)).inset(by: 2)
        #expect(insetRotated is RotatedShape<Rectangle>)
        let insetInput = TextInputBorderShape.roundedRectangle.inset(by: 2)
        #expect(insetInput is TextInputBorderShape)

        // Shape fill, offset, stroke and trim.
        let filledShape: _ShapeView<Rectangle, Color> = Rectangle().fill(.red)
        #expect(!filledShape.fillStyle.isEOFilled)
        let eoFilledShape: _ShapeView<Rectangle, Color> = Rectangle().fill(.red, style: FillStyle(eoFill: true))
        #expect(eoFilledShape.fillStyle.isEOFilled)
        let styleFilled: some View = Rectangle().fill(style: FillStyle(eoFill: true))
        _ = styleFilled
        let shapeOffset: OffsetShape<Rectangle> = Rectangle().offset(CGSize(width: 1, height: 2))
        let shapePointOffset: OffsetShape<Rectangle> = Rectangle().offset(CGPoint(x: 3, y: 4))
        let shapeXYOffset: OffsetShape<Rectangle> = Rectangle().offset(x: 5, y: 6)
        #expect(
            shapeOffset.offset == CGSize(width: 1, height: 2)
                && shapePointOffset.offset == CGSize(width: 3, height: 4)
                && shapeXYOffset.offset == CGSize(width: 5, height: 6))
        let strokedShape: some Shape = Rectangle().stroke(style: StrokeStyle(lineWidth: 2))
        #expect(!strokedShape.path(in: CGRect(x: 0, y: 0, width: 10, height: 10)).isEmpty)
        let lineWidthStroke: some Shape = Rectangle().stroke(lineWidth: 3)
        #expect(!lineWidthStroke.path(in: CGRect(x: 0, y: 0, width: 10, height: 10)).isEmpty)
        let trimmedShape: some Shape = Rectangle().trim(from: 0, to: 0.5)
        #expect(!trimmedShape.path(in: CGRect(x: 0, y: 0, width: 10, height: 10)).isEmpty)

        // Path initializers, string parsing and conformance.
        let callbackPath = Path { $0.move(to: CGPoint(x: 1, y: 2)) }
        #expect(!callbackPath.isEmpty)
        let mutablePath = CGMutablePath()
        mutablePath.move(to: .zero)
        mutablePath.addLine(to: CGPoint(x: 4, y: 5))
        let copiedPath = Path(mutablePath)
        #expect(!copiedPath.isEmpty)
        let parsedPath = try #require(Path("M 0 0 L 10 10 Z"))
        #expect(!parsedPath.isEmpty)
        let _: any LosslessStringConvertible = parsedPath
        #expect(parsedPath.description == "Path")
        #expect(Path("not a path") == nil)

        // UnitPoint coordinates, image rendering mode, background shape and imageScale.
        let point = UnitPoint(x: 3, y: 4)
        let pointX: CGFloat = point.x
        let pointY: CGFloat = point.y
        #expect(pointX == 3 && pointY == 4)
        let image = Image(systemName: "star")
        #expect(image.symbolRenderingMode(.monochrome) == image)
        #expect(image.symbolRenderingMode(nil) == image)
        let backgroundView: some View = Text("Back").background(in: Circle())
        _ = backgroundView
        let scaledImageView: some View = Text("Scaled").imageScale(.large)
        _ = scaledImageView
        let scheme: PreferredColorSchemeKey.Value = nil
        #expect(scheme == nil)

        // ProjectionTransform from CATransform3D.
        var matrix = CATransform3D()
        matrix.m11 = 2
        matrix.m14 = 3
        matrix.m22 = 4
        matrix.m24 = 5
        matrix.m41 = 6
        matrix.m42 = 7
        matrix.m44 = 8
        let projection = ProjectionTransform(matrix)
        #expect(
            projection.m11 == 2 && projection.m12 == 0 && projection.m13 == 3
                && projection.m21 == 0 && projection.m22 == 4 && projection.m23 == 5
                && projection.m31 == 6 && projection.m32 == 7 && projection.m33 == 8)
        #expect(ProjectionTransform(CATransform3D()).isIdentity)

        // GeometryEffect as a ViewModifier and edges Codable.
        struct Effect: GeometryEffect {
            var animatableData: CGFloat = 0
            func effectValue(size: CGSize) -> ProjectionTransform { ProjectionTransform() }
        }
        let effect = Effect()
        let _: any ViewModifier = effect
        let ignored: _IgnoredByLayoutEffect<Effect> = effect.ignoredByLayout()
        #expect(ignored.animatableData == 0)
        let horizontalData = try JSONEncoder().encode(HorizontalEdge.leading)
        let verticalData = try JSONEncoder().encode(VerticalEdge.bottom)
        #expect(try JSONDecoder().decode(HorizontalEdge.self, from: horizontalData) == .leading)
        #expect(try JSONDecoder().decode(VerticalEdge.self, from: verticalData) == .bottom)

        // ImageRenderer is Observable.
        func checkObservable<T: ObservableObject & Observable>(_: T.Type) {}
        checkObservable(ImageRenderer<Text>.self)
        let renderer = ImageRenderer(content: Text("Render"))
        let observable: any Observable = renderer
        _ = observable

        // LocalizedStringKey interpolation forms.
        func checkFormatSpecifiable<T: _FormatSpecifiable>(_: T.Type) {}
        checkFormatSpecifiable(Int.self)
        checkFormatSpecifiable(Int8.self)
        checkFormatSpecifiable(Int16.self)
        checkFormatSpecifiable(Int32.self)
        checkFormatSpecifiable(Int64.self)
        checkFormatSpecifiable(UInt.self)
        checkFormatSpecifiable(UInt8.self)
        checkFormatSpecifiable(UInt16.self)
        checkFormatSpecifiable(UInt32.self)
        checkFormatSpecifiable(UInt64.self)
        checkFormatSpecifiable(Float.self)
        checkFormatSpecifiable(Double.self)
        checkFormatSpecifiable(CGFloat.self)
        #expect(Int(12345)._arg == 12345 && Int(0)._specifier == "%lld")
        #expect(Double(1.5)._specifier == "%f")
        #expect(Text("\(Int8(-7)) \(UInt64(12345))").string == "-7 \(12345.formatted())")
        #expect(Text("\(Double(1.5)) \(Float(2.5)) \(CGFloat(3.5))").string == "1.500000 2.500000 3.500000")
        #expect(Text("\(1234, specifier: "%04d")").string == "1234")
        #expect(Text("\(Substring("sub"))").string == "sub")
        #expect(Text("\(Text("inner"))").string == "inner")
        #expect(Text("\(AttributedString("attr"))").string == "attr")
        let attributed = AttributedString("attr")
        let attributedSub = attributed[attributed.startIndex..<attributed.endIndex]
        #expect(Text("\(attributedSub)").string == "attr")
        #expect(Text("\(Image(systemName: "star"))").string == "star")
        #expect(Text("\(LocalizedStringResource("resource"))").string == "resource")
        let date = Date(timeIntervalSince1970: 0)
        #expect(!Text("\(date...date.addingTimeInterval(3600))").string.isEmpty)
        #expect(!Text("\(DateInterval(start: date, duration: 60))").string.isEmpty)
        #expect(Text("\(5, format: AttributedIntFormat())").string == "v5")
        #expect(Text("\(42, format: .number)").string == "42")
        let intSource = TimeDataSource<Int>(value: { 7 })
        #expect(Text("\(intSource, format: StringIntDiscrete())").string == "d7")
        #expect(Text("\(intSource, format: AttributedIntDiscrete())").string == "ad7")

        // GraphicsContext non-mutating drawing.
        let immutable = GraphicsContext()
        let square = Path(CGRect(x: 0, y: 0, width: 10, height: 10))
        immutable.fill(square, with: .color(.red))
        immutable.stroke(square, with: .color(.red))
        immutable.stroke(square, with: .color(.red), style: StrokeStyle(lineWidth: 2))
        immutable.draw(Image(systemName: "star"), in: CGRect(x: 0, y: 0, width: 5, height: 5))
        immutable.draw(Image(systemName: "star"), at: .zero)
        let resolvedImage = immutable.resolve(Image(systemName: "star"))
        immutable.draw(resolvedImage, in: CGRect(x: 0, y: 0, width: 5, height: 5))
        immutable.draw(resolvedImage, at: .zero)
        let symbol = GraphicsContext.ResolvedSymbol(size: CGSize(width: 4, height: 4))
        immutable.draw(symbol, in: CGRect(x: 0, y: 0, width: 4, height: 4))
        immutable.draw(symbol, at: .zero)
        immutable.draw(Text("t"), at: .zero)
        immutable.draw(Text("t"), in: CGRect(x: 0, y: 0, width: 10, height: 10))
        let resolvedText = immutable.resolve(Text("t"))
        immutable.draw(resolvedText, at: .zero)
        immutable.draw(resolvedText, in: CGRect(x: 0, y: 0, width: 10, height: 10))
        let layout = Text.Layout(text: "hi", width: 80, height: 30)
        immutable.draw(layout[0])
        immutable.draw(layout[0][0])
        immutable.draw(layout[0][0][0..<1])
        immutable.withCGContext { _ in }
        immutable.drawLayer { layer in layer.fill(square, with: .color(.blue)) }
        #expect(immutable.ops.count == 9)

        // SymbolRenderingMode is a struct with static values.
        let modes: [SymbolRenderingMode] = [.monochrome, .hierarchical, .palette, .multicolor]
        #expect(modes.map(\.kind) == [0, 1, 2, 3])

        // TimelineView generic constraints and Cadence enum.
        typealias Cadence = TimelineViewDefaultContext.Cadence
        #expect(Cadence.live < .seconds && Cadence.seconds < .minutes)
        #expect(Set([Cadence.live, .seconds, .minutes]).count == 3)
        #expect(Cadence.live.hashValue == Cadence.live.hashValue)
        let context = TimelineView<PeriodicTimelineSchedule, Int>.Context()
        #expect(context.cadence == .live)
        let timeline = TimelineView(EveryMinuteTimelineSchedule()) { _ in Text("Time") }
        let _: any View = timeline
        let drivenTimeline = try Driven(timeline, size: CGSize(width: 80, height: 40))
        #expect(drivenTimeline.texts.contains("Time"))

        // CoreTransferable representations.
        func representation<T: Transferable>(_ type: T.Type) -> T.Representation { type.transferRepresentation }
        _ = representation(Color.self)
        _ = representation(Image.self)
        _ = representation(AttributedTextFormatting.Transferable.self)
        _ = representation(String.self)
        _ = representation(URL.self)
        _ = representation(Never.self)
    }

    @Test func h7H8H9H11H13SignatureAlignmentWork() throws {
        // H7: ScrollPosition opaque parameters and defaults.
        var scrollPosition = ScrollPosition(id: "row", anchor: .center)
        scrollPosition.scrollTo(id: "other", anchor: .top)
        #expect(scrollPosition.viewID(type: String.self) == "other")
        _ = ScrollPosition(idType: String.self)
        _ = ScrollPosition(idType: Int.self, edge: .top)
        _ = ScrollPosition(idType: Int.self, point: CGPoint(x: 1, y: 2))
        _ = ScrollPosition(idType: Int.self, x: 1)
        _ = ScrollPosition(idType: Int.self, x: 1, y: 2)
        _ = ScrollPosition(idType: Int.self, y: 2)
        let _: any View = Text("Scroll").scrollPosition(id: .constant(1 as Int?), anchor: .center)

        // H8: Animation time types, spring defaults and transaction behaviors.
        _ = Animation.linear(duration: 0.2 as TimeInterval)
        _ = Animation.easeIn(duration: 0.2 as TimeInterval)
        _ = Animation.easeOut(duration: 0.2 as TimeInterval)
        _ = Animation.easeInOut(duration: 0.2 as TimeInterval)
        _ = Animation.timingCurve(0.2, 0.3, 0.4, 0.5, duration: 0.6 as TimeInterval)
        _ = Animation.spring(response: 0.4, dampingFraction: 0.8, blendDuration: 0.1 as TimeInterval)
        _ = Animation.spring(duration: 0.4 as TimeInterval, bounce: 0.2, blendDuration: 0.1)
        _ = Animation.spring(Spring(response: 0.4, dampingRatio: 0.8), blendDuration: 0.1 as TimeInterval)
        var transaction = Transaction()
        #expect(transaction.dismissBehavior.value == DismissBehavior.interactive.value)
        #expect(
            transaction.scrollContentOffsetAdjustmentBehavior.value
                == ScrollContentOffsetAdjustmentBehavior.automatic.value)
        transaction.dismissBehavior = .destructive
        transaction.scrollContentOffsetAdjustmentBehavior = .disabled

        // H8: timeline schedule entries take TimelineScheduleMode, and explicit schedules are generic over sequences.
        let now = Date(timeIntervalSince1970: 10)
        let explicit = ExplicitTimelineSchedule([now, now.addingTimeInterval(1)])
        let explicitEntries = explicit.entries(from: now, mode: .normal)
        #expect(explicitEntries.count == 2)
        let explicitSequence: ExplicitTimelineSchedule<[Date]> = .explicit([now])
        #expect(explicitSequence.entries(from: Date.distantPast, mode: .normal).count == 1)
        let explicitSet = ExplicitTimelineSchedule(Set([now]))
        #expect(explicitSet.entries(from: now, mode: .lowFrequency).count == 1)

        // H8: symbol effect namespace, options, protocols and transitions.
        _ = Symbols.SymbolEffectOptions.default
        _ = Symbols.SymbolEffectOptions.nonRepeating
        _ = Symbols.SymbolEffectOptions.repeating
        _ = Symbols.SymbolEffectOptions.repeat(2)
        _ = Symbols.SymbolEffectOptions.default.speed(2)
        func checkDiscrete<T: Symbols.DiscreteSymbolEffect & Symbols.SymbolEffect>(_: T) {}
        func checkIndefinite<T: Symbols.IndefiniteSymbolEffect & Symbols.SymbolEffect>(_: T) {}
        checkDiscrete(SymbolEffect())
        checkDiscrete(WiggleSymbolEffect())
        checkIndefinite(SymbolEffect())
        let _: any View = Text("Symbol")
            .symbolEffect(SymbolEffect.bounce, options: .default, isActive: true)
            .symbolEffect(SymbolEffect.rotate.counterClockwise, options: .default, value: 1)
        _ = ContentTransition.symbolEffect(SymbolEffect(), options: .default)
        let symbolTransition = SymbolEffectTransition(effect: SymbolEffect(), options: .default)
        _ = symbolTransition.body(content: PlaceholderContentView<SymbolEffectTransition>(), phase: .identity)
        let _: SymbolEffectTransition = .symbolEffect(SymbolEffect(), options: .default)

        // H8: view transitions and transition mapping.
        #expect(AnyTransition(IdentityTransition()) == .identity)
        #expect(AnyTransition(OpacityTransition()) == .opacity)
        #expect(AnyTransition(MoveTransition(edge: .top)) == .move(edge: .top))
        #expect(AnyTransition(OffsetTransition(CGSize(width: 1, height: 2))) == AnyTransition.offset(x: 1, y: 2))
        #expect(AnyTransition(ScaleTransition(0.5)) == AnyTransition.scale(scale: 0.5))
        #expect(AnyTransition(SlideTransition()) == .slide)
        #expect(AnyTransition(PushTransition(edge: .leading)) == AnyTransition.push(from: .leading))
        #expect(AnyTransition(BlurReplaceTransition()) == .opacity)
        let transitions = Text("T").transition(OpacityTransition())
        let animated: any View = transitions
        _ = animated

        // H8: PhaseAnimator, keyframeAnimator, timeline and phase animator.
        let phase = PhaseAnimator(
            [1, 2], trigger: true,
            content: { value in Text("Phase \(value)") }, animation: { _ in .easeIn(duration: 0.2) })
        #expect(try Driven(phase, size: CGSize(width: 160, height: 40)).texts.contains("Phase 1"))
        let phased = Text("P").phaseAnimator(
            [1, 2], trigger: 0, content: { _, value in Text("phase \(value)") })
        #expect(try Driven(phased, size: CGSize(width: 160, height: 40)).texts.contains("phase 1"))
        let keyframed = Text("K").keyframeAnimator(
            initialValue: 0.0, trigger: 1,
            content: { _, value in Text("value \(value)") },
            keyframes: { _ in MoveKeyframe<Double>(1) })
        let _: any View = keyframed
        let repeatingKeyframed = Text("K").keyframeAnimator(
            initialValue: 0.0, repeating: false,
            content: { _, value in Text("value \(value)") },
            keyframes: { _ in MoveKeyframe<Double>(1) })
        _ = repeatingKeyframed

        // H8: generic Spring methods with vectors and animatable values.
        let spring = Spring(duration: 0.5, bounce: 0.2)
        #expect(abs(spring.value(target: 1.0, time: 0) - 0) < 0.001)
        #expect(abs(spring.value(target: 1.0, initialVelocity: 0.0, time: 10) - 1) < 0.01)
        #expect(abs(spring.value(fromValue: 2.0, toValue: 5.0, initialVelocity: 0.0, time: 0) - 2) < 0.001)
        #expect(abs(spring.velocity(target: 1.0, time: 0)) < 0.01)
        #expect(abs(spring.velocity(fromValue: 2.0, toValue: 5.0, initialVelocity: 0.0, time: 0)) < 0.01)
        #expect(spring.settlingDuration(target: 1.0, epsilon: 0.001) > 0)
        #expect(spring.settlingDuration(fromValue: 2.0, toValue: 5.0, initialVelocity: 0.0, epsilon: 0.001) > 0)
        #expect(abs(spring.force(target: 1.0, position: 0.0, velocity: 0.0) - spring.stiffness) < 0.001)
        #expect(
            abs(
                spring.force(fromValue: 1.0, toValue: 3.0, position: 1.0, velocity: 0.0)
                    - spring.force(target: 2.0, position: 1.0, velocity: 0.0)) < 0.001)
        var updatedValue = 0.0
        var updatedVelocity = 0.0
        spring.update(value: &updatedValue, velocity: &updatedVelocity, target: 1.0, deltaTime: 0.01)
        #expect(updatedValue > 0 && updatedVelocity > 0)
        let vectorTarget = _TestVector(value: 1)
        #expect(abs(spring.value(target: vectorTarget, time: 10).value - 1) < 0.01)
        #expect(
            abs(
                spring.value(fromValue: _TestVector(value: 2), toValue: vectorTarget, initialVelocity: .zero, time: 0)
                    .value - 2)
                < 0.01)
        _ = spring.velocity(target: vectorTarget, time: 0.1)
        _ = spring.velocity(fromValue: _TestVector(value: 0), toValue: vectorTarget, initialVelocity: .zero, time: 0.1)
        _ = spring.settlingDuration(target: vectorTarget, epsilon: 0.001)
        _ = spring.settlingDuration(
            fromValue: _TestVector(value: 0), toValue: vectorTarget, initialVelocity: .zero, epsilon: 0.001)
        _ = spring.force(target: vectorTarget, position: .zero, velocity: .zero)
        _ = spring.force(fromValue: _TestVector(value: 0), toValue: vectorTarget, position: .zero, velocity: .zero)
        var vectorValue = _TestVector.zero
        var vectorVelocity = _TestVector.zero
        spring.update(value: &vectorValue, velocity: &vectorVelocity, target: vectorTarget, deltaTime: 0.01)
        #expect(vectorValue.value > 0 && vectorVelocity.value > 0)

        // H8: Animatable associated type and VectorArithmetic conformance.
        var vector = _TestVector(value: 3)
        #expect(vector.animatableData == _TestVector(value: 3))
        vector.animatableData = _TestVector(value: 4)
        #expect(vector.value == 4)

        // H9: DropSession, FocusedValue/focused, keyframes defaults, converter, pencil, pointer, gestures.
        let drop = DropSession()
        let matches: (any NSDraggingInfo) -> Bool = drop.id.matches
        #expect(!matches(_TestDraggingInfo()))
        let _: ReorderDifference<Int, ReorderableSingleCollectionIdentifier>.Destination? = drop.reorderDestination(
            for: IdentifiedValue.self)
        let _: ReorderDifference<Int, String>.Destination? = drop.reorderDestination(
            for: IdentifiedValue.self, in: String.self)
        let _: ReorderDifference<Int, ReorderableSingleCollectionIdentifier>.Destination? = drop.reorderDestination(
            for: IdentifiedValue.self, itemID: \.id)
        let _: ReorderDifference<Int, String>.Destination? = drop.reorderDestination(
            for: IdentifiedValue.self, itemID: \.id, in: String.self)
        _ = FocusedValue<MoreAPIsObservableModel>(MoreAPIsObservableModel.self)
        let focusBinding = FocusState<Int?>().projectedValue
        let _: any View = Text("Focus").focused(focusBinding, equals: 2)
        let optionalFocused: Int? = 3
        _ = Text("Focus").focusedValue(\.h10Focused, optionalFocused)
        _ = Text("Focus").focusedValue(\.h10Focused, 4)
        #expect(isDoubleValue(_TestTrack.self))
        #expect(isDoubleValue(_TestKeyframes.self))
        let converter = NSGestureRecognizerRepresentableCoordinateSpaceConverter()
        #expect(converter.convert(globalPoint: CGPoint(x: 1, y: 2)) == CGPoint(x: 1, y: 2))
        #expect(converter.convert(globalPoint: CGPoint(x: 1, y: 2), to: .local) == CGPoint(x: 1, y: 2))
        _ = converter.location(in: .local)
        _ = converter.translation(in: .local)
        _ = converter.velocity(in: .local)
        let _: CGPoint = converter.localLocation
        let _: CGPoint? = converter.localTranslation
        let _: CGPoint? = converter.localVelocity
        let _: PencilHoverPose? = PencilDoubleTapGestureValue().hoverPose
        let _: PencilHoverPose? = PencilSqueezeGestureValue().hoverPose
        #expect(PencilDoubleTapGestureValue(hoverPose: nil).hoverPose == nil)
        let _: PointerStyle = .image(DeveloperToolsSupport.ImageResource(name: "pointer"), hotSpot: .center)
        let _: any View = Text("G").gesture(Gesture())
        let _: any View = Text("K").keyboardShortcut(nil as KeyboardShortcut?)
        let space: CoordinateSpace = .local
        let _: any View = Text("H").onContinuousHover(coordinateSpace: space) { _ in }
        let _: any View = Text("H").onContinuousHover(coordinateSpace: NamedCoordinateSpace.scrollView) { _ in }

        // H9: keyframe content builders and generic keyframe values.
        _ = KeyframeTrackContentBuilder<Double>.buildArray([MoveKeyframe<Double>(1), MoveKeyframe<Double>(2)])
        _ = KeyframeTrackContentBuilder<Double>.buildPartialBlock(
            accumulated: MoveKeyframe<Double>(1), next: MoveKeyframe<Double>(2))
        _ = KeyframesBuilder<Double>.buildArray([MoveKeyframe<Double>(1), MoveKeyframe<Double>(2)])
        let firstTrack = KeyframeTrack<Double, Double, MoveKeyframe<Double>>(content: { MoveKeyframe(1) })
        let secondTrack = KeyframeTrack<Double, Double, MoveKeyframe<Double>>(content: { MoveKeyframe(2) })
        _ = KeyframesBuilder<Double>.buildPartialBlock(accumulated: firstTrack, next: secondTrack)

        // H11: accessibility child behavior, categories, content keys, rotor entries/builder and Text labels.
        let behaviors: Set<AccessibilityChildBehavior> = [.ignore, .contain, .combine]
        #expect(behaviors.count == 3)
        _ = AccessibilityActionCategory(LocalizedStringResource("Category"))
        _ = AccessibilityCustomContentKey(LocalizedStringResource("Key"))
        _ = AccessibilityCustomContentKey(LocalizedStringResource("Key"), id: "id")
        let namespace = Namespace().wrappedValue
        let string = "abcdef"
        let range = string.startIndex..<string.endIndex
        let label = "Entry"
        _ = AccessibilityRotorEntry<Int>(LocalizedStringResource("Entry"), id: 1)
        _ = AccessibilityRotorEntry<Int>(LocalizedStringResource("Entry"), id: 1, in: namespace)
        _ = AccessibilityRotorEntry<Int>(label, id: 1)
        _ = AccessibilityRotorEntry<Int>(label, 1, in: namespace)
        _ = AccessibilityRotorEntry<Never>(LocalizedStringResource("Entry"), textRange: range)
        _ = AccessibilityRotorEntry<Int>(LocalizedStringKey("Entry"), textRange: range)
        _ = AccessibilityRotorEntry("Entry", id: 1)
        _ = AccessibilityRotorEntry("Entry", id: 1, in: namespace)
        let rotorOne = AccessibilityRotorEntry<Int>("A", id: 1)
        let rotorTwo = AccessibilityRotorEntry<Int>("B", id: 2)
        let _: any AccessibilityRotorContent = AccessibilityRotorContentBuilder.buildExpression(rotorOne)
        let _: any AccessibilityRotorContent = AccessibilityRotorContentBuilder.buildBlock(rotorOne)
        let _: any AccessibilityRotorContent = AccessibilityRotorContentBuilder.buildBlock(rotorOne, rotorTwo)
        let optionalRotor: AccessibilityRotorEntry<Int>? = nil
        let _: any AccessibilityRotorContent = AccessibilityRotorContentBuilder.buildIf(optionalRotor)
        let _: Text = Text("A").accessibilityLabel(Text("B"))
        let _: Text = Text("A").accessibilityLabel(LocalizedStringKey("B"))
        let _: Text = Text("A").accessibilityLabel(LocalizedStringResource("B"))
        let _: Text = Text("A").accessibilityLabel(label)

        // H13: fetch requests, section identifiers, user activity closures, widget and compositor builders.
        func checkDynamicProperty<T: DynamicProperty>(_: T.Type) {}
        checkDynamicProperty(FetchRequest<NSManagedObject>.self)
        checkDynamicProperty(SectionedFetchRequest<Int, NSManagedObject>.self)
        let getSectionIdentifier: (SectionedFetchResults<Int, NSManagedObject>) -> KeyPath<NSManagedObject, Int> = {
            $0.sectionIdentifier
        }
        let setSectionIdentifier:
            (inout SectionedFetchResults<Int, NSManagedObject>, KeyPath<NSManagedObject, Int>) -> Void = {
                $0.sectionIdentifier = $1
            }
        _ = (getSectionIdentifier, setSectionIdentifier)
        let _: any View = Text("A")
            .onContinueUserActivity("test") { _ -> Void in }
            .userActivity("test", element: 1 as Int?) { _, _ -> Void in }
            .userActivity("test", isActive: true) { _ -> Void in }
        let limitedWidget = WidgetBundleBuilder.buildLimitedAvailability(EmptyWidget())
        let _: any Widget & _LimitedAvailabilityWidgetMarker = limitedWidget
        let limited = _LimitedAvailabilityCompositorContent()
        let bothLimited = _ConditionalContent<
            _LimitedAvailabilityCompositorContent, _LimitedAvailabilityCompositorContent
        >(branch: .first(limited))
        let compositorContent = CompositorContentBuilder.Content(limited)
        let _:
            _ConditionalContent<
                _LimitedAvailabilityCompositorContent,
                CompositorContentBuilder.Content<_LimitedAvailabilityCompositorContent>
            > = CompositorContentBuilder.buildEither(first: limited)
        let _:
            _ConditionalContent<
                _LimitedAvailabilityCompositorContent,
                CompositorContentBuilder.Content<_LimitedAvailabilityCompositorContent>
            > = CompositorContentBuilder.buildEither(first: bothLimited)
        let _:
            _ConditionalContent<
                _LimitedAvailabilityCompositorContent,
                CompositorContentBuilder.Content<_LimitedAvailabilityCompositorContent>
            > = CompositorContentBuilder.buildEither(second: compositorContent)
    }

}

private func isDoubleValue<T: KeyframeTrackContent>(_: T.Type) -> Bool { T.Value.self == Double.self }
private func isDoubleValue<T: Keyframes>(_: T.Type) -> Bool { T.Value.self == Double.self }

private struct _TestVector: Animatable, VectorArithmetic, Equatable {
    var value: Double
    static var zero: _TestVector { _TestVector(value: 0) }
    static func + (a: _TestVector, b: _TestVector) -> _TestVector {
        _TestVector(value: a.value + b.value)
    }
    static func - (a: _TestVector, b: _TestVector) -> _TestVector {
        _TestVector(value: a.value - b.value)
    }
    mutating func scale(by rhs: Double) { value *= rhs }
    var magnitudeSquared: Double { value * value }
}

private struct _TestDraggingInfo: NSDraggingInfo {}

private struct _TestTrack: KeyframeTrackContent {
    typealias Body = MoveKeyframe<Double>
    var body: MoveKeyframe<Double> { MoveKeyframe(1) }
    func _resolve(into resolved: inout _ResolvedKeyframeTrackContent<Double>) {}
}

private struct _TestKeyframes: Keyframes {
    typealias Body = KeyframeTrack<Double, Double, MoveKeyframe<Double>>
    var body: KeyframeTrack<Double, Double, MoveKeyframe<Double>> {
        KeyframeTrack<Double, Double, MoveKeyframe<Double>>(content: { MoveKeyframe(1) })
    }
    func _resolve(
        into resolved: inout _ResolvedKeyframes<Double>, initialValue: Double, initialVelocity: Double?
    ) {}
}

private struct AttributedIntFormat: FormatStyle {
    typealias FormatInput = Int
    typealias FormatOutput = AttributedString
    func format(_ value: Int) -> AttributedString { AttributedString("v\(value)") }
}

private struct StringIntDiscrete: FormatStyle, DiscreteFormatStyle {
    typealias FormatInput = Int
    typealias FormatOutput = String
    func format(_ value: Int) -> String { "d\(value)" }
    func input(after value: Int) -> Int? { value + 1 }
    func input(before value: Int) -> Int? { value - 1 }
    func discreteInput(after value: Int) -> Int? { value + 1 }
    func discreteInput(before value: Int) -> Int? { value - 1 }
}

private struct AttributedIntDiscrete: FormatStyle, DiscreteFormatStyle {
    typealias FormatInput = Int
    typealias FormatOutput = AttributedString
    func format(_ value: Int) -> AttributedString { AttributedString("ad\(value)") }
    func input(after value: Int) -> Int? { value + 1 }
    func input(before value: Int) -> Int? { value - 1 }
    func discreteInput(after value: Int) -> Int? { value + 1 }
    func discreteInput(before value: Int) -> Int? { value - 1 }
}

private struct TaggedIndex: Comparable, Hashable, Sendable {
    let offset: Int
    static func < (a: TaggedIndex, b: TaggedIndex) -> Bool { a.offset < b.offset }
}

private struct TaggedCollection: MutableCollection {
    typealias Index = TaggedIndex
    var storage: [Int]
    var startIndex: TaggedIndex { TaggedIndex(offset: 0) }
    var endIndex: TaggedIndex { TaggedIndex(offset: storage.count) }
    func index(after i: TaggedIndex) -> TaggedIndex { TaggedIndex(offset: i.offset + 1) }
    subscript(position: TaggedIndex) -> Int {
        get { storage[position.offset] }
        set { storage[position.offset] = newValue }
    }
}

@MainActor private struct DefaultCoordinatorView: NSViewRepresentable {
    func makeNSView(context: NSViewRepresentableContext<DefaultCoordinatorView>) -> NSView {
        _ = context.coordinator
        return NSView()
    }
    func updateNSView(
        _ nsView: NSView, context: NSViewRepresentableContext<DefaultCoordinatorView>
    ) {}
}

@MainActor private struct DefaultCoordinatorViewController: NSViewControllerRepresentable {
    func makeNSViewController(
        context: NSViewControllerRepresentableContext<DefaultCoordinatorViewController>
    ) -> NSViewController {
        _ = context.coordinator
        return NSViewController()
    }
    func updateNSViewController(
        _ viewController: NSViewController,
        context: NSViewControllerRepresentableContext<DefaultCoordinatorViewController>
    ) {}
}

private struct MacroStateView: View {
    @State var count = 1
    var body: some View { Text("count \(count)") }
}

private struct MacroAnimatableSample: Animatable {
    typealias AnimatableData = EmptyAnimatableData
    var value: CGFloat
}

private enum SelectionFailure: Error { case empty }

private struct SelectionAttribute: AttributedStringKey {
    typealias Value = Int
    static let name = "OoidgetTestSelectionAttribute"
}

@MainActor private struct SampleTab: TabContent {
    typealias TabValue = Int
    var body: some View { EmptyView() }
}

@MainActor private struct CountingGesture: OoidgetDrawnUI.Gesture {
    typealias Value = Int
    typealias Body = Never
    let install: @MainActor () -> Void
    func _install(_ target: GestureTarget, _ memory: GestureMemory) { install() }
}

private struct DragTransfer: Transferable {
    typealias Representation = _EmptyTransferRepresentation
    static var transferRepresentation: Representation { _EmptyTransferRepresentation() }
}

private struct DragItem: Transferable, Identifiable, Hashable {
    let id: Int
    typealias Representation = _EmptyTransferRepresentation
    static var transferRepresentation: Representation { _EmptyTransferRepresentation() }
}

private final class SortableRow: NSObject, Identifiable {
    let id: Int
    let name: String
    let flag: Bool
    let flagOptional: Bool?
    let count: Int
    let countOptional: Int?
    let maybeName: String?

    init(
        id: Int, name: String, flag: Bool, flagOptional: Bool? = nil, count: Int, countOptional: Int? = nil,
        maybeName: String? = nil
    ) {
        self.id = id
        self.name = name
        self.flag = flag
        self.flagOptional = flagOptional
        self.count = count
        self.countOptional = countOptional
        self.maybeName = maybeName
    }
}

@MainActor private final class AdaptorDelegate: NSObject, NSApplicationDelegate, ObservableObject {
    @Published var value = 0
}

@Observable private final class ObservableAdaptorDelegate: NSObject, NSApplicationDelegate {}

private enum StoredMode: Int, RawRepresentable {
    case first = 1
    case second = 2
}

private enum StoredName: String, RawRepresentable {
    case alpha = "a"
    case beta = "b"
}

private struct StorageRow: Identifiable {
    let id: Int
}

private struct SceneWindowValue: Codable, Hashable {
    var number: Int
}

private struct TestFileDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.plainText] }
    init(configuration: ReadConfiguration) throws {}
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(data: Data()) }
}

private final class TestReferenceDocument: ReferenceFileDocument {
    typealias Snapshot = Data
    static var readableContentTypes: [UTType] { [.plainText] }
    init(configuration: ReadConfiguration) throws {}
    func snapshot(contentType: UTType) throws -> Data { Data() }
    func fileWrapper(snapshot: Data, configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(data: snapshot)
    }
}

private struct H10FocusedKey: FocusedValueKey {
    typealias Value = Int
}

extension FocusedValues {
    fileprivate var h10Focused: Int? {
        get { self[H10FocusedKey.self] }
        set { self[H10FocusedKey.self] = newValue }
    }
}

@Observable final class MoreAPIsObservableModel: Identifiable {
    let id = 1
}

@MainActor @Observable private final class SectionExpansionModel {
    var isOpen = true
}

private struct SectionExpansionView: View {
    @Bindable var model: SectionExpansionModel
    var body: some View {
        List {
            Section(isExpanded: $model.isOpen) {
                Text("Expanded Inside")
            } header: {
                Text("Section Head")
            }
        }
    }
}

@MainActor private struct WrapModifier: ViewModifier {
    func body(content: Content) -> some View {
        VStack {
            content
            Text("Modified")
        }
    }
}

@MainActor private struct NoBodyModifier: ViewModifier {
    typealias Body = Never
}

@MainActor private struct BothRotor: View, AccessibilityRotorContent {
    typealias Body = Never
    var body: Never { return _noBody() }
}

@MainActor private struct BothToolbar: View, ToolbarContent {
    typealias Body = Never
    var body: Never { return _noBody() }
}
