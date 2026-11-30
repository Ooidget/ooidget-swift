# ooidget-swift

Swift apps over [Ooidget](https://ooidget.org) components, with no C or C++ of their own: an app declares its screens
and its logic, and depends on this package. The windows are ooidget-native's application host
([`ooidget_app.h`](https://ooidget.org/spec/app-host)).

| | |
|---|---|
| `OoidgetKit` | `Application`, `Window`, `JSON`: the host in Swift. `Screen`, `ScreenStack`, `ScreenWindow`: the app loop. `UIThread`: calls from other threads. `UIResources`, `BundleTokens`: the interface's files. `ScreenSnapshot`: screens drawn into PNGs. |
| `OoidgetTesting` | For an app's tests: `SharedApplication`, `HostDrive` (input to a headless window), `StoredPNG`, `TemporaryFolder`. |
| `build.sh` | Builds, tests, runs and installs an app (Linux, macOS). |
| `tools/pack.mjs` | An app's `UI/src` packed into `UI/<id>.bundle.json`, its references checked. |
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

```swift
let ui = UIThread(app)
let title = try ui.run { screen.title }   // from any other thread; waits for the UI thread
// once app.run() returns: ui.shutDown(), then stop whatever calls in
```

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

## Tests

`./test.sh`: the tools' tests, the package's (headless) and the Hello example's pictures.

Licence: Apache-2.0 ([LICENSE](LICENSE)).
