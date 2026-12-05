# ooidget-swift

Swift apps over [Ooidget](https://ooidget.org) components, with no C or C++ of their own: an app declares its screens
and its logic, and depends on this package. The windows are ooidget-native's application host
([`ooidget_app.h`](https://ooidget.org/spec/app-host)).

| | |
|---|---|
| `OoidgetKit` | `Application`, `Window`, `JSON`: the host in Swift. `Screen`, `ScreenStack`, `ScreenWindow`: the app loop. `KitList`: the kit's list. `UIThread`: calls from other threads. `UIResources`, `BundleTokens`: the interface's files. `ScreenSnapshot`: screens drawn into PNGs. |
| `OoidgetViews` | Components said in Swift. |
| `OoidgetSwiftUI`, `SwiftUI` | An early adapter for SwiftUI source, over Ooidget ([Adapters](#adapters)). |
| `OoidgetTesting` | For an app's tests: `SharedApplication`, `HostDrive` (input to a headless window), `StoredPNG`, `TemporaryFolder`. |
| `build.sh` | Builds, tests, runs and installs an app (Linux, macOS). |
| `tools/pack.mjs` | An app's `UI/src` packed into `UI/<id>.bundle.json`, with the kit's components it uses, its references checked. |
| [`kit`](kit) | Components apps use by name: `ooidget_list`, `ooidget_list_row`. |
| `tools/swift-types.mjs` | Swift types from components' interfaces. |
| `cmake/OoidgetHost.cmake` | The host, built by an app that has CMake targets of its own. |
| [`Examples/Hello`](Examples/Hello) | A whole app: two screens, under 100 lines of Swift. |

Needs Swift 6, CMake, node, pkg-config and the libraries ooidget-native lists, and the checkouts of
[ooidget-native](https://github.com/Ooidget/ooidget-native) and
[ooidget-core](https://github.com/Ooidget/ooidget-core): beside this one, or where `OOIDGET_NATIVE_DIR` and
`OOIDGET_CORE_DIR` say. Windows has no script here yet.

## An app

```
MyApp/
  Package.swift            .package(name: "ooidget-swift", path: "../ooidget-swift"); an executable product "myapp"
  Sources/MyApp/           screens (Screen), a ScreenWindowDelegate, main: --snapshot <folder>, else the window
  UI/src/                  *.json components, *.js their modules, tokens.json, fonts.json
  UI/assets/icon/myapp.svg
  build.sh                 exec ../ooidget-swift/build.sh --name "My App" --id myapp "$@"
```

```sh
./build.sh                    # the host, the bundle, the app (release)
./build.sh test               # and its tests, headless
./build.sh snapshot <folder>  # and its screens as pictures
./build.sh run
./build.sh install            # Linux: the icon and launcher, for this user
./build.sh swift build        # swift build, run or test, set up to find the library
```

The options are at the head of [`build.sh`](build.sh). `--id` names the executable product, the bundle, the icon, the
desktop entry and so the window's Wayland app id.

## Finding the host library

`Package.swift` names no path and has no `unsafeFlags` (SwiftPM refuses them in a versioned dependency): the
`COoidgetApp` system library target is found through `ooidget-app.pc`, which ooidget-native installs.

- **Build:** `build.sh` builds the host and installs it into a prefix inside the app's build folder
  (`.build/ooidget-host/prefix`, or `<host>/build/prefix` with `--host`), and puts that `pkgconfig` folder first in
  `PKG_CONFIG_PATH`.
- **Run:** the library is in no system folder, so `build.sh` links the app's programs with an rpath to that prefix
  (`-Xlinker -rpath`, on the command line). A program run from the build folder, and the installed launcher, which
  starts it there, load it from there.
- **Without the script** (a bare `swift build` or `swift test`, an IDE): set `PKG_CONFIG_PATH` to the prefix's
  `lib/pkgconfig` and pass `-Xlinker -rpath -Xlinker <prefix>/lib`, or install the host where the system's loader
  looks. `./build.sh swift test` does both for you.

A packaged app (a copy that runs without the source tree) is not made by these scripts: it would carry the library,
a `<id>-ui` folder beside the program (`UIResources.locate`) and an rpath of its own.

## Screens

A `Screen` is a window's model: the root component it shows, its state, the commands it answers. It never touches a
window, so tests drive it without one. `ScreenWindow` runs it: pushes the state members that changed, gives it slices
of the work it has left, shows screens in turn and goes back, and hands the app its own requests
(`ScreenAction.app`). Everything runs on the UI thread; another thread (a server's) calls in through `UIThread`:

A screen that is [`@Observable`](https://developer.apple.com/documentation/observation), or whose `state` reads an
`@Observable` model, needs no command for a change to show: whatever changes what `state` read, the window pushes the
members that differ, on the run loop and at most once a frame. Such values are changed on the UI thread.

```swift
@Observable final class ClockScreen: Screen {
    let root = "clock"
    let title = "Clock"
    var time = ""  // set it from anywhere on the UI thread
    var state: JSON { ["time": .string(time)] }
    func handle(_ command: String, _ params: JSON) -> [ScreenAction] { [] }
}
```

```swift
let ui = UIThread(app)
let title = try ui.run { screen.title }   // from any other thread; waits for the UI thread
// once app.run() returns: ui.shutDown(), then stop whatever calls in
```

## Lists

`ooidget_list` is a list of rows (a title, a detail at its end; 28 design units high) that builds only the rows in
sight. A screen keeps a `KitList` for it:

```swift
@Observable final class BooksScreen: Screen {
    let root = "books"
    let title = "Books"
    var books = KitList([KitList.Row(id: "b1", title: "Emma", detail: "1815")])

    var state: JSON { .object(books.members) }  // rows, selected, scrollY
    func handle(_ command: String, _ params: JSON) -> [ScreenAction] {
        if case .opened(let row)? = books.handle(command, params) { return [.app(Open(book: row.id))] }
        return []
    }
    func wrote(_ patch: JSON) { books.wrote(patch) }  // how far the wheel scrolled it
}
```

```json
{ "use": "ooidget_list", "frame": { "l": 0, "t": 0, "r": 0, "b": 0 },
  "bind": { "rows": "rows", "selected": "selected", "scrollY": "scrollY" } }
```

- The selection is the screen's: a click or the arrows, Page, Home and End ask for one and for the scroll that shows
  it (`listSelect`), which `handle` takes; a double click or Return opens (`listOpen`). Commands name a row by its
  `id` (no two rows may share one), so one for a row since removed does nothing. Set `selection` yourself, and
  `scroll(to:)` a row to put it at the top (or as near as the list's end lets it be) - after `handle`, to scroll
  elsewhere than it asked. With no row selected, a step takes the first row in sight.
- The app's `tokens.json` defines its colours in every theme: `list.page`, `list.ink`, `list.detail`,
  `list.selection`, `list.focus`. `pack.mjs` fails for a theme that lacks one.
- A component of the app's named `ooidget_list_row` draws the rows in place of the kit's.
- Two lists on a screen: `KitList(rows, name: "book")` gives `bookRows`, `bookSelected` and `bookScrollY`; bind those,
  and give the component `"props": { "name": "book" }`.
- A screen reader is told the rows in sight as a list box's options, the selected one as selected. A row of the app's
  own says so by an `aria` of `{ "selected": "s.index === s.listSelected" }`: the list binds its selection to the
  row's member `listSelected`.
- Rows are sent whole when any of them changes. A frame costs a little for every row, in sight or not: the core makes
  a view only for the rows in sight, but places them all.

## Components in Swift

`OoidgetViews` says components in Swift, made into the bundle as the app starts:

```swift
import OoidgetViews

let button = Component(
    "button", about: "A button.", size: (104, 32), state: ["label": ""],
    module: "export const interaction = { click(s) { return { $cmd: 'press' }; } };"
) {
    Shape(name: "face").radius(7).fill("{page.button}")
    Text("s.label").box(0, 7, 104, 18).size(14).color("{page.ink}").align(.center)
}
.role("button").label("s.label").focusable()

let page = Component("page", about: "The first screen.", size: (480, 320)) {
    Shape().fill("{page.paper}")
    Child(button).frame(l: 20, t: 20, w: 104, h: 32).props(["label": "Greet"])
}

let bundle = try resources.bundle(adding: [page])  // the app's bundle, these and all they use: a window's `bundle`
```

A misspelled property or frame member does not compile; a child naming a component that is not there throws.
Expressions, module code, tokens, state members and `{ fn }` names are strings, checked by nothing until they run.
There are modifiers for the common properties of shapes (fill, stroke), texts and children; `.property(name, value)`
sets any other. The kit's components come only through `pack.mjs`: a bundle has `ooidget_list` when a JSON component
of the app uses it. An example: [HelloViewsTests](Tests/OoidgetViewsTests/HelloViewsTests.swift), Hello's screens.

## Typed state and commands

With `build.sh --types Sources/MyApp/UITypes.swift=my_editor` (kept in git), each component named gets from its
[`interface`](https://ooidget.org/spec/interface), before every build:

- `MyEditorState`: its props, the screen's whole state (`var state: JSON { MyEditorState(...).json }`);
- `MyEditorCommand`: its events but the host's `window.*`, made from a command (`init?(method, params)`).

A member or command that is misspelled, missing, of another type or no longer declared does not compile:

```swift
func handle(_ command: String, _ params: JSON) -> [ScreenAction] {
    guard let command = MyEditorCommand(command, params) else { return [] }
    switch command {  // (no default: a new event must be answered)
    case .select(let id): ...
    case .save: ...
    }
}
```

A prop or parameter of `"type": ["string", "null"]`, or an object's property not `required`, is optional; a string `enum` is a Swift
enum; a schema with no single type is `JSON`. Commands the screen is sent by others (`clipboardFailed`, its own
`.later`) are not the component's: match them by name first. What the component writes (`Screen.wrote`) is not typed.

## Closing

A window closed by someone other than the app - its close button, the compositor, a root's `window.close`,
`Window.requestClose()`, `Application.requestQuit()`, `.back` from the bottom screen - can be kept: a
`ScreenWindowDelegate`'s `screenWindowShouldClose` (or, without a `ScreenWindow`, `Window.onCloseRequest`) answers false,
has the screen ask the person, and closes with `window.close()`, which asks no one, once it may. An edit under way is
committed first, so the screen judges all there is. A quit closes every window or none. With no say, nothing changes.
`Application.quit()` ends the loop unasked, and a process told to end (SIGTERM) just ends: the library handles no signals.

## Checking a module

`app.checkModule(name:source:)` says whether a text compiles as an ES module, for an editor of components' modules: nil,
or the engine's message with a line and a UTF-16 column (neither where it names no place). Nothing of the module runs and
its imports are not looked for: what it throws at its top level, and an unknown import, show only as `app.call` loads it.

## Adapters

Source written for Apple's frameworks, compiled against modules of the same names that draw through Ooidget. Early: as
much of each as real screens needed. The plan is in [tasks/adapters.md](tasks/adapters.md).

`SwiftUI` has two engines for now. The default one emits an Ooidget component tree (below). The newer one lays out and
draws everything itself, into one draw-list slot: `OOIDGET_ADAPTERS=drawn` picks it, and with it come `AppKit`,
`Security` and `UniformTypeIdentifiers`. Nothing else depends on either, and under Apple's names they are products only
where Apple has none, or with `OOIDGET_APPLE_ADAPTERS=1`.

### The draw list's engine

```swift
let application = try AdapterFonts.application(name: "mine")    // the host, set in the substitute fonts
Symbols.provider = { name in ... }        // the app's own drawings for SF Symbol names
let scene = try SceneWindow(application, title: "Mine", view: MyView(), size: CGSize(width: 900, height: 640))
application.run()

let host = ViewHost(application, view: MyView(), size: size)       // or without a window
host.click(host.render().element("Save", role: "button")!.frame.origin)
host.handle(.key(key: 13, modifiers: .init()))                     // input as a slot gives it
```

`render()` gives the draw list with what it shows: elements (role, label, value, frame), the places of words and form
boxes (`boxes`), words, title and the symbol names that have no drawing. `SceneWindow(headless:)` and `window.writeSnapshot(to:scale:)` write pictures with no
screen. It needs a host built with [host/patches](host/patches) (the draw list), as `test.sh` builds it; the patch also
carries image, backdrop, asset and line-metrics calls that nothing in Swift makes yet.

- **There:** state, bindings, `@Observable` updates, environment; stacks, `Spacer`, `Divider`, `GeometryReader`,
  shapes, gradients; text with wrapping, truncation, attributed runs and inline Markdown; buttons and styles, toggles,
  text and secure fields with own editing, menus, menu pickers, `List` with selection and arrow keys, `Form` (grouped),
  `Section`, `LabeledContent`, `Label`, `ContentUnavailableView`, `ScrollView` (wheel), `NavigationSplitView` with
  toolbar and search field, sheets, alerts, confirmation dialogs, context menus, tooltips, file importer (the desktop's
  dialog), Tab, Return and Escape; light and dark.
- **Does nothing, silently:** `dropDestination` (never called: the host delivers no drags), `withAnimation` and every
  animation and transition (changes are at once), `mask`, `textSelection`, `listStyle`, `formStyle`, `contentShape`,
  `contentTransition`, `allowsHitTesting`, `monospacedDigit`, `searchable`'s `placement`, `ToolbarItemPlacement`,
  `.toolbar` outside a `NavigationSplitView` (its items are not drawn), `keyboardShortcut` on what holds no button and
  `onSubmit` on what holds no field.
- **Limits:** one window at a time (the clipboard, "show in file manager" and appearance hooks are the latest
  window's); one view value placed twice shares its `@State`; a Foundation `Timer` set while nothing else happens waits
  for the next input or change; SVG drawings from the symbol provider read `M L H V C A Z` only and stop at anything
  else; `fileImporter`'s content types only choose between folders and files. Not tried on Apple platforms, where some
  of its stand-ins for Foundation's types are likely to clash.
- **Stands in:** the spinner is still; `glassEffect` and materials are flat veils; corners are circular; no scroll bars;
  a security-scoped URL grants nothing (`false`); `openWindow` only says on stderr that it cannot;
  the clipboard is written to the system's but read only for what this process wrote; the Keychain is memory only and
  says so on stderr at the first key (an app that notes elsewhere that a key is saved still says so after a restart, when
  the key is gone); fonts are Inter and JetBrains Mono (from `OOIDGET_ADAPTER_FONTS` or the system's);
  a symbol with no drawing is a crossed box.
- **Fitted to macOS 27** (against offscreen dumps of one real window and a table of its metrics): system colours, line
  heights, the widths of the substitute faces, and the measures of grouped forms, sidebar lists, search fields, labels,
  bordered buttons, switches and empty views. Everything else (toolbar, sidebar material, selection, menus, alerts,
  focus rings, checkboxes, pop-ups, symbol sizes) is written from memory and fitted to nothing.
- **Speed** (release, input to the window holding its new list, painting apart): about 4 ms a change in a window of
  some tens of controls; about 3 ms with 500 flat buttons in a scroll view. Every change resolves the whole view.

### The component tree's engine

`OoidgetSwiftUI` is the implementation, and builds everywhere.

```swift
let window = try LiveWindow(application, title: "Mine", view: MyView(), size: CGSize(width: 540, height: 560))
application.run()                         // its controls act on the view, and the window follows its state

let host = ViewHost(MyView(), size: size, measure: HostTextMeasure(application))   // or without a window
await host.settle()                       // the view's .task
let bundle = host.bundle()                // an Ooidget bundle showing the view; its root is SceneBundle.root
host.send("sui.press", ["id": "..."])     // a command from its controls: the view's action runs
```

A live window needs a call the host does not have yet, `oo_window_set_bundle` (`Window.replaceBundle`): the bundle
replaced with the focus and an edit under way kept (while the button is down, the replacement waits; an open menu keeps
its old choices, and picks by value). It is a patch to ooidget-native in [host/patches](host/patches):
`host/patched.sh <folder>` exports the two checkouts' HEAD there and applies it, and the host is configured with
`-DOOIDGET_CORE_DIR=<folder>/ooidget-core -DOOIDGET_NATIVE_DIR=<folder>/ooidget-native` (`test.sh` does). Over the stock
host `Window.canReplaceBundle` is false and everything else builds and runs as before. Replacing is for trees of
tens of parts: 500 controls take some 85 ms a change.

- **There:** `View`, `@ViewBuilder`, `@State`, `@Binding`, `@Environment(\.dismiss)`; `VStack`, `HStack`, `Spacer`,
  `Divider`, `Text`, `Image(systemName:)`, `Label`, `Button`, `Toggle`, `TextField`, `Picker`, `List`, `ForEach`,
  `ProgressView`, `ContentUnavailableView`; their common modifiers, `.task` and `.onChange(of:)`.
- **Order:** a part that comes later is put after the others in the bundle, whatever its place on screen, so that those
  keep theirs: Tab order and stacking can differ from the layout, and places of parts gone stay as gaps.
- **Not there:** scrolling, `@Observable` updates, `ZStack`, gestures, animation, sheets, dark appearance. `keyboardShortcut`, `listStyle`,
  `contentShape` and `monospacedDigit` do nothing; the spinner is still; the few `systemName` pictures are own
  stand-ins, a crossed box for the others.

## Tests

`./test.sh`: the tools' tests, the packages' (headless) and the Hello example's pictures.

Licence: MIT ([LICENSE](LICENSE)), copyright (c) 2026 Ooidget Contributors.
