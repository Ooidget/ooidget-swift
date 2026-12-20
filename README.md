# ooidget-swift

Swift apps over [Ooidget](https://ooidget.org) components, with no C or C++ of their own: an app declares its screens
and its logic, and depends on this package. The windows are ooidget-native's application host
([`ooidget_app.h`](https://ooidget.org/spec/app-host)).

## Where it fits

Ooidget is a specification of components and a set of implementations. This repository is the Swift binding of the
desktop one: [ooidget-core](https://github.com/Ooidget/ooidget-core) is the engine that lays out and draws a bundle,
[ooidget-native](https://github.com/Ooidget/ooidget-native) is the desktop host over it (windows, input, files; a C
API), and ooidget-swift calls that host from Swift and adds, on top, adapters that let source written for Apple's
frameworks run over it. [ARCHITECTURE.md](https://github.com/Ooidget/ooidget-spec/blob/main/ARCHITECTURE.md) in
ooidget-spec says how the repositories fit together and where each is built from.

| | |
|---|---|
| `OoidgetKit` | `Application`, `Window`, `JSON`: the host in Swift. `Screen`, `ScreenStack`, `ScreenWindow`: the app loop. `KitList`: the kit's list. `UIThread`: calls from other threads. `UIResources`, `BundleTokens`: the interface's files. `ScreenSnapshot`: screens drawn into PNGs. |
| `OoidgetViews` | Components said in Swift. |
| `SwiftUI`, `AppKit` and others | Early adapters: source written for Apple's frameworks, over Ooidget ([Adapters](#adapters)). |
| `OoidgetTesting` | For an app's tests: `SharedApplication`, `HostDrive` (input to a headless window), `StoredPNG`, `TemporaryFolder`. |
| `build.sh` | Builds, tests, runs and installs an app (Linux, macOS). |
| `tools/pack.mjs` | An app's `UI/src` packed into `UI/<id>.bundle.json`, with the kit's components it uses, its references checked. |
| [`kit`](kit) | Components apps use by name: `ooidget_list`, `ooidget_list_row`. |
| `tools/swift-types.mjs` | Swift types from components' interfaces. |
| `cmake/OoidgetHost.cmake` | The host, built by an app that has CMake targets of its own. |
| `host/patches`, `host/patched.sh` | Calls the host does not have yet, as patches to ooidget-native ([below](#host-patches)). |
| [`Examples/Hello`](Examples/Hello) | A whole app: two screens, under 100 lines of Swift. |

## Requirements

Linux (Wayland) or macOS; there is no script for Windows yet. The host is built from source, so the build needs:

- a Swift 6 toolchain (`swift-tools-version: 6.0`; developed on 6.4), with `swift format`;
- CMake 3.22 or newer, a C++ compiler, Node.js (the pack tool, and its tests), `pkg-config`; Ninja is used when found;
- the checkouts of [ooidget-core](https://github.com/Ooidget/ooidget-core) and
  [ooidget-native](https://github.com/Ooidget/ooidget-native) beside this one, or where `OOIDGET_CORE_DIR` and
  `OOIDGET_NATIVE_DIR` say. The host is built from their committed `HEAD`, with the patches in `host/patches`;
- on Linux, what ooidget-native's host links: Cairo (with FreeType), FreeType, fontconfig, libpng, HarfBuzz,
  wayland-client 1.23 or newer, wayland-cursor, xkbcommon, wayland-protocols 1.36 or newer, D-Bus (`dbus-1`) and zlib; EGL,
  OpenGL ES 3 and wayland-egl are used when found. A distribution with an older Wayland (Ubuntu 24.04 has 1.22) needs a
  newer one built first: ooidget-native's README says how;
- for the adapters on Linux, libsecret (`libsecret-1`), which `Security` keeps passwords in. The Apple-named adapters
  are built on Linux only; on macOS they are left to Apple's own unless `OOIDGET_APPLE_ADAPTERS=1`;
- also for the adapters on Linux, FFmpeg's libraries and headers (`libavformat`, `libavcodec`, `libswscale`,
  `libavutil`), with which `AVFoundation` reads video files' pictures (stills and silent playback; common containers and
  codecs only, from plain files). `Metal` draws with OpenGL 4.5 through libEGL, found at run time; without one it says
  there is no GPU. The `ffmpeg` program is used by the video tests, which are skipped without it;
- to run the keychain's own test, `dbus-run-session` and Python 3 with `gi` (`test.sh` says when it skips it);
- for text as the adapters are fitted to, the Inter and JetBrains Mono fonts, from `OOIDGET_ADAPTER_FONTS` or the
  system's; without them the host's own face is used and said once on standard error.

## Build and test

```sh
./test.sh      # everything below, headless
```

`test.sh` runs the pack tool's tests (node), `swift format lint --strict`, the package's tests, the keychain's on a
message bus of its own, and builds the Hello example and draws its screens. Nothing opens a window or reaches your
session's keyring. To be certain nothing opens on a desktop, and that no frame uses the GPU:

```sh
env -u WAYLAND_DISPLAY -u DISPLAY OOIDGET_UI_GPU=0 ./test.sh
```

The first run builds the host (minutes); later runs rebuild it only when ooidget-core's or ooidget-native's `HEAD`, or a
patch, changed. [CONTRIBUTING.md](CONTRIBUTING.md) has the rest, and `.github/workflows/ci.yml` runs this on Linux.

No file in the tree is a symlink, so a checkout on a filesystem without them (Windows) is whole; only the scripts
above are not made for it.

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

`OoidgetViews` lets you write components in Swift; they are added to the bundle as the app starts:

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

## Host patches

Patches to ooidget-native, for calls its host does not have yet. They apply, with no fuzz and in the order of
their names, to **ooidget-native `44a3513`** on top of **ooidget-core `b929ead`**; a later commit of either may need
them regenerated (`host/patched.sh` stops with the patch that no longer fits). `host/patched.sh <folder>` exports the
two checkouts' `HEAD` there and applies them, and the host is configured with
`-DOOIDGET_CORE_DIR=<folder>/ooidget-core -DOOIDGET_NATIVE_DIR=<folder>/ooidget-native` (`test.sh` does). Over the
stock host everything else builds and runs as before; each call is looked up as the app runs, and a flag says whether
the host has it.

- **`01-slot-draw-list`** (`DrawListHost.isAvailable`): `oo_window_slot_draw_list` fills a slot with a draw list (the
  bytes of `DrawList.h`: paths, fills, strokes, shadows, text, clips, opacity and transforms), refusing a list that
  cannot be drawn, with its reason; `oo_window_snapshot_png` writes a window's frame as a PNG with no screen;
  `oo_window_slot_keys` names the slot that has the keys; `oo_app_line_width` measures a line as the list draws it. It
  also carries the image and backdrop commands, `oo_window_list_asset` and `oo_app_line_metrics`, which nothing in this
  package calls yet: an app drawing its own windows does. A list is drawn on the canvas's own target, not on a Skia frame
  (`OOIDGET_SKIA_FRAME`): there it is refused.
- **`02-window-input`** (`DrawListHost.canSendInput`): `oo_window_input` gives a window's slot the input a person would
  (move, buttons, wheel, keys with modifiers, text, leaving), through the host's own input path. `Window.sendInput`
  uses it, so a test or a check can drive a window from the host's input to the SwiftUI view. UI thread only (the
  window's own: it traps from another). Each event is given with its own modifiers as the keys the window finds down,
  and nothing is left held; a wheel's point is the screen's, as on Windows, on every platform; a point beyond a 16-bit
  message's reach lies outside the window. A window never shown is laid out first, by drawing a frame offscreen.
- **`03-live-bundle`** (`Window.canReplaceBundle`): `oo_window_set_bundle` replaces a window's bundle, keeping its
  focus and an edit under way: what has the same place among its siblings goes on (while the button is down the
  replacement waits; an open menu keeps its old choices, and picks by value). It is for apps that make their interface
  as they run, and the adapters do not use it.
- **`08-draw-list-glass`**: draw commands for glass and materials (`glass`: two blurs, levels and a bend at the edge,
  applied to what shows under an outline, open groups and layers included) and for a group blurred as one (`pushBlur`,
  `popBlur`). `OOIDGET_UI_FRAME_DUMP` writes each frame of a window to a file, for `tools/gl_glass.sh`, the test of that
  path. Reading through groups and layers is written for Linux only. Like every draw list, none of it is drawn on a Skia
  frame, which refuses the list.
- **`09-card-effects`**: on a graphics card those effects, `.blur` and blurred shadows are shaders over textures, with
  the CPU path's recipe (the same box passes, color math and bend map), so a frame reads no pixel back. The card path
  needs `GL_EXT_color_buffer_float` or `GL_EXT_color_buffer_half_float`; without either, windows are drawn on the CPU,
  and the host says so once. A window of draw lists is drawn again only where a list changed (grown over each glass
  and blurred group it touches), and that is the damage it is presented with; other windows still compare tiles, which reads a small mask back. It also fixes a
  shadow drawn around glass showing under it on the card (an even-odd clip lost its hole). The card's pictures are
  within 8 of 255 levels of the CPU's on 99.5% of a frame, 12 on 99.9% and never past 24, over patterned test frames
  (`tests/GpuFrame_test.cpp` in the patch) on an RTX 5080, a Ryzen's graphics and llvmpipe. Real frames of Tango's
  Welcome differ more, at the carousel's rotated, blurred side cards, where rotated and shrunk pictures are sampled. The
  largest difference is what it was before this patch (188 of 255 at single pixels), but more pixels differ: 99.5% are
  within 20 (15 before) and 99.9% within 50 (46), and about 3,900 pixels are past 24 (3,020).

  Known costs, left as they are: a glass's bend map is kept by its outline to a sixteenth of a pixel, so glass that
  moves by parts of a pixel makes it again; each presented frame is copied whole for the next tile comparison; the frame
  dump's counts are one set for the process, not one a window.
- **`10-post-wakeups`**: posted work has one wake-up pending at a time, and after each batch of it a window whose paint
  waits is painted, so work that keeps coming (the main queue's) no longer leaves a window blank. A paint also takes
  over a slot fill's own request for a frame, and on Linux a timer that is due is heard between two queued messages,
  where Windows would wait for the queue to empty (a queue that never does would starve animations).
- **`11-display-p3`**: the canvas holds Display P3, as the Mac's screen composites (tango's oracle: a translucent blue over
  white blends to 159, 204, 243 in P3's numbers where sRGB's give 153, 204, 242; an edge's coverage, a fade, `brightness`,
  `contrast`, `saturation`, `hueRotation`, `colorInvert`, `colorMultiply` and `.blur` all come out of the same formulas
  worked on P3's numbers). Colours and pictures come into it from sRGB (`DisplayP3.h`, lookup tables): the shim's brushes,
  gradient stops, sprite tints, clears, text ink, SVG paints (the cache of a parsed document is by canvas space), decoded
  pictures, a colour emoji's own picture (a run drawn to a group, which is taken to P3 and painted: turned or mirrored too, nothing kept
  between calls; a layer a colour font draws in the text's own colour would be taken once more, and the fonts in use have
  none), the pixels
  an app gives (`devicePixels`, live pictures, slots' `oo_window_slot_pixels`, `texture`, `fillPattern`, `rasterImage*`, a
  soft glow's colour). A frame goes back to sRGB where it leaves: the CPU's present converts what changed since the last
  (gray is not touched), the card's present, the pass that was a plain copy (`SmokeShader.h`), converts the frame (a device
  that cannot build that shader draws on the CPU), and `Canvas::captured`, so snapshots, frame dumps and tests, is sRGB (a
  frame on the card is taken there in floats as it is read). Not converted: the scene renderer
  (`OOIDGET_UI_RENDERER=scene`), a mask's tile (`maskPattern`: alpha only), `.backdrop`'s fitted matrices, which now act on
  P3.
  **Precision**: the card draws into half floats (`RGBA16F`; the card path already needs `EXT_color_buffer_half_float`), the
  CPU into 8 bits, where a level of P3 is up to 3 of sRGB's at the dark end. Over all 16,777,216 sRGB colours drawn as a
  pixel and read as the window shows it (`[.p3full]` in `GpuFrame_test.cpp`): on the card 0.13% change, none by 2 or more,
  the worst by 1; on the CPU 47.98% change, 6.02% by 2 or more, the worst by 9 (a pure green's red comes back as 8, which
  the Mac shows for half of blue as well). What a blur, a backdrop or a glass holds is in half floats too (the box of
  `Effects::Box`): 5,832 colours of a lattice drawn as cells under a 1.5 px blur or a backdrop and read in the cell's middle
  (`GpuFrame_test.cpp`) come back from the card unchanged (0.00% changed, worst 0), from the CPU as the plain colours do
  (44.51% changed, 4.72% by 2 or more, worst 8); with the box in 8 bits the card did what the CPU does (46.98% changed,
  worst 8). Cairo's own 128-bit float surface (`CAIRO_FORMAT_RGBA128F`) draws the same
  window-sized scene in 3.05 times the time of its 8-bit one (39.4 ms against 12.9 ms, 1920x1080, rounded translucent
  panels, gradients, pictures), before the 4 times the memory every pixel reader here (glass, blurs, the present) would
  cost, over a limit of a quarter more, so the CPU stays at 8 bits. Tests of a colour on a CPU canvas take it as its round
  trip through 8 bits exactly, and within a level on the card.
  A bitmap's drawing (Core Graphics' contexts, `oo_app_draw_list_pixels`) is not in P3: Core Graphics keeps it in the
  bitmap's own colour space, sRGB, and its pixels come back as they were (`OOIDGET_RASTER_P3=1`: in P3, which the glass
  probes need to be compared with the screen). Glass and materials work on what the canvas holds, as their fits were in P3;
  a canvas that holds sRGB and asks (`Canvas::glassInDisplayP3`, which a Windows or macOS host's has on) takes the colours
  there first and back after, as that patch's first version did on every canvas, on the CPU and on the card. The card's blur
  keeps the CPU's three boxes up to a standard deviation of 24 pixels (it did to 10), so a popover's blurs, which the
  half-size Gaussian missed by up to 22 of 255, match the CPU's within 1 (9 at a single pixel).
- **`13-projective-picture`**: draw commands for a picture seen through a projective transform (`pushProject`,
  `popProject`: what a view turned in space, `rotation3DEffect`, is drawn through). What is drawn between them is one
  picture, kept in a layer the size of the area it reaches (the list says it, as a blurred group's), and laid over what is
  under it through the 3 x 3 matrix, with the clips, opacity, blurs and glass round it applying to the result as to any
  group. The layer is not cut at the window's edge: what lies off the window is drawn as far as the window can see of it
  once it is turned (never past half a window beyond each side), so a card turned near the edge keeps its far side. A
  destination pixel is taken back through the inverse into the layer (`ooidget-native/Projection.h`, one set of numbers for
  both paths) and read with a bilinear fetch of the layer's pixel centres; its coverage comes from the distances to the
  edges of the polygon the box lands on (up to five), so an edge along the pixels is antialiased exactly, a sliver thinner
  than a pixel is as faint as it is wide, and a pixel at a corner is up to a quarter too faint. Where the layer has a hard
  edge (its alpha leaps by more than a quarter between the pixel's middle and corners) the pixel is the mean of 4 x 4
  places in it, as a minified or edge-on picture would otherwise be lighter or darker than its area. The CPU walks only
  the pixels within the polygon, the window and the clips, and looks for a hard edge only where the layer's alpha, kept as
  a range for each 4 x 4 block of it, says that one could be (the same pixels as looking everywhere: `Projection_test.cpp`
  compares them); the card draws the polygon's box as one pass (`kProject`, the same maths per fragment: every
  fragment's point is the exact perspective-correct one, as interpolated texture coordinates over a quad would be, with no
  seam where two triangles meet), into a texture it lays like a blurred group's. The plane is cut where its divisor is
  1e-3, as Core Animation cuts it at the eye, and the part before the eye is drawn (a door turned past the eye shows what
  is in front of it, out to the window's edge); what is wholly behind the eye, or seen edge-on, or has a matrix that does not
  turn back, shows nothing; there is no affine stand-in. A canvas that cannot make a group draws what follows as it is.
  The card's frame is within 8 of 255 levels of the CPU's, on 99.9% of the pixels and at the worst, over turned cards
  (some hung off the window, with a square of another colour on them: `GpuFrame_test.cpp`). What it costs: the median time to
  draw and present a frame of Welcome while the carousel moves (`tasks/linux/glass-timing`, about 200 frames on the card
  and 70 to 80 on the CPU a run), 58.5 ms with the patch as it was and 48.4 now on the CPU, and 2.1 ms then and
  2.1 now on an RTX 5080 (in an earlier run of the same harness, without the patch 44.6 ms and with its first version
  53.5). What only the card does (the `kProject` pass, the layer kept per surface, the groups it isolates) is proved by
  `GpuFrame_test`'s `projected`, `projected-edge` and `projected-blurred` scenes and its disc case, CPU and card compared;
  the CPU's side by `Projection_test` and by tango's oracle, which draws on the CPU only. A view turned with no
  perspective is an affine transform and is drawn as one (`pushTransform`), not resampled.
- **`18-shadow-groups`**: draw commands for what casts a shadow (`pushShadow`, `popShadow`). What is drawn between them is
  one picture, and its own shape (the alpha of every pixel) in the shadow's color, blurred and moved, is laid under it;
  a view turned in the plane casts one too. On the CPU a blurred shadow is kept for the next frame and made again only
  when its shape, size or color changed; on the card it is a shader, and nothing is read back. The two are within the
  limits of `09-card-effects` of each other (`tests/GpuFrame_test.cpp`).
- **`19-spare-framebuffers`**: on the card 128 of the layers' framebuffers are kept for the next frame instead of 32,
  in the same 256 MB. Views faded one by one make many small layers of many sizes, and more than 32 were in use: the
  carousel of tango's Welcome made ten anew each frame, over a millisecond of it on an RTX 5080, and now makes none.
- **`20-fitted-text`**: a draw command for text on a line of a given width (`fittedText`): room after every character
  (tracking), digits of one width when asked, and what is then left of the width shared by the gaps. The shaping step does
  it, which the CPU and the card share, so a line is one command however it is spaced. Linux's layouts only: elsewhere the
  words are drawn as the face sets them (`tools/gl_text.sh` compares the CPU's frame with the card's).
- **`21-blended-groups`**: draw commands for a picture put onto what is under it by a blend mode (`pushGroup`, `popGroup`),
  which a mask is made of too, and three paints: a gradient in an ellipse, one that sweeps round a point, and pixels (a
  mesh gradient's). Mode 255 is no group: what is in it is drawn straight.
- **`22-clear-within-clip`**: a frame of which only a part is drawn again on the graphics card is cleared only there. In a
  window with the app's own title bar, which is cleared before each frame, the rest of it turned black.
- **`23-next-frame`**: `oo_window_next_frame` tells the app when the display can show the window's next frame, by the
  compositor's frame callback. What an app draws itself then moves at the monitor's own rate. A timer held it to 60 frames a
  second.

The aim is for each to land in ooidget-native, and the patch here to go.

## Adapters

Source written for Apple's frameworks, compiled against modules of the same names that draw through Ooidget. Early: as
much of each as real screens needed. The plan is in [tasks/adapters.md](tasks/adapters.md).

`AppKit` is a window and view base over one draw-list slot; `SwiftUI` lays out and draws its own views in an
`NSHostingView` on that base. With them come `Security` and `UniformTypeIdentifiers`. Nothing else depends on them, and under Apple's names they are products only where Apple has
none, or with `OOIDGET_APPLE_ADAPTERS=1`.

### AppKit

`NSApplication`, `NSWindow`, the `NSView` tree (frames, flipping, hit testing, autoresizing, tracking areas), the
responder chain and first responder, `NSEvent` from the slot's input with local monitors, and `NSBezierPath`,
`NSGraphicsContext` and `CGContext` into the draw list; with the colours, appearance, pasteboard and workspace.
SwiftUI's `NSHostingView` and `NSViewRepresentable` put each in the other. A `SceneWindow` is a host window with an
`NSWindow` (`appKitWindow`) whose content view hosts the SwiftUI view.

Tracking areas tell their owner as AppKit does: entered where the pointer is inside the area's rect (not the view's),
exited once, only from an area it entered, moves to those that ask, and during a drag only those marked
`enabledDuringMouseDrag`. A display request made while a window draws is kept for the next frame, and a state change
inside one (or a size changed, or an intrinsic size invalidated after the view was drawn) is drawn again, at a display's
interval and up to eight times in a row, before a loop is reported.

- **Not there:** `CGColor` and `CGPath` in drawing (colours are set through `NSColor`), layers, images and text drawn
  by a view, view controllers, controls, menus, cursors, drags, gesture recognisers, `NSTextView` and field editors
  (SwiftUI's fields edit themselves), anything declared `@objc`.
- **Differs:** a view's `bounds` cannot be scrolled or scaled; Ctrl is Command and Alt is Option (the Super key
  changes no flags: the host does not report it); there is no run loop of AppKit's own (the host's), and a view is drawn whole with its window.

### SwiftUI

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
screen. It needs a host built with [the patches](#host-patches), as `test.sh` builds it.

- **There:** state, bindings, `@Observable` updates, environment; stacks, `Spacer`, `Divider`, `GeometryReader`,
  shapes, gradients; text with wrapping, truncation, attributed runs, inline Markdown, `tracking` and `kerning` (spaced text is drawn a
  character at a time, so ligatures come apart, under kerning too, where Apple keeps them; a run holding right-to-left
  characters is not spaced); buttons and styles, toggles,
  text and secure fields with own editing, menus, menu pickers and segmented ones (whose arrow keys work only while a
  `focused` binding gives them the focus, as a click does not; in a segmented one a `ForEach` without `.tag` tags its
  segments with its elements' ids, which the other picker styles do not do yet outside a `Menu`: their pop-ups leave
  such views out), `Menu` with its `menuStyle` and `menuIndicator`, `List` with selection and arrow keys, `Form` (grouped),
  `Section`, `LabeledContent`, `Label`, `ContentUnavailableView`, `ScrollView` (wheel), `NavigationSplitView` with
  toolbar and search field, sheets, alerts, confirmation dialogs, context menus, tooltips, file importer (the desktop's
  dialog), Tab, Return and Escape; `focusable` and `onKeyPress`; `keyboardNavigation()`, with which Tab goes to buttons too; light and dark.
- **Turned in space:** `rotation3DEffect` about any axis, anchor and `anchorZ`, with `perspective` as SwiftUI has it
  (measured on the Mac to a fiftieth of a point: the plane is turned about the anchor and seen by an eye on the axis
  through it, the longer side of the view over `perspective` away; 0 is none), as a projected picture
  ([patch 13](#host-patches)), so it blurs, fades, clips and casts a shadow like the rest. Clicks and hovers reach it where it is
  seen, and so what is inside a `scaleEffect` or `rotationEffect`. A view turned past a quarter turn is seen from behind, mirrored.
- **Shadows** are cast by what is drawn, with the radius as the blur's standard deviation, and by each view of a
  container on those under it, as on the Mac: a text on its own background, a badge on its card. A clip, a turn and a
  view turned in space cast as one; through a fade or a scale each view casts its own, not scaled. One thing differs
  from the Mac: a blurred container casts one shadow here, where on the Mac each view in it casts its own.
- **Fades:** `.opacity` fades each view of a container by itself, as on the Mac, so that what one covers of another
  shows through it, also through clips, turns, scales and blurs; `.compositingGroup()` makes one picture of them first.
  A view and its own shadow fade as one. A `.transition(.opacity)`, a view that comes or goes and a disabled control
  fade as one picture.
- **Animation:** `withAnimation`, `.animation(_:value:)` and `.transaction`; timing curves, springs and
  `interpolatingSpring` with `delay`, `speed` and repeats; the transitions `opacity`, `scale`, `move`, `slide`,
  `offset`, `asymmetric` and `combined`; `matchedGeometryEffect` (with `isSource`). Only what changes inside
  `withAnimation` takes its animation. For that, a call may make the view up to two more times: before the block, if
  changes are not drawn yet, and as it ends. A `withAnimation` inside it with another animation adds up to two more. A
  spring delayed, sped or repeated runs on top of the one running instead of taking it over (SwiftUI merges two springs
  with the same delay or speed; here they stack). No recording checks these or repeating springs. What changes over
  time is what a modifier sets (`opacity`, `scaleEffect`, `offset`, `rotationEffect`, `position`, a fixed `frame`,
  `padding`, `shadow`) and the colors of shapes and text. Curves, changes made while others run, transitions and color
  mixing are tested against recordings of SwiftUI on macOS 27.2 (`Tests/OoidgetDrawnUITests/Animations`).
- **Layout changes** made under `withAnimation` or `.animation(_:value:)` are animated. Shapes, symbols, pictures,
  canvases, controls, AppKit views, clips, shadows and glass move and resize; text moves, already wrapped as it will
  be at the end. Stacks and the selectable rows of a list move with all that is in them, so what comes into one on its
  way comes there too (a stack that was empty leads nothing). What is seen is what is pressed. The layout itself is made
  at once. Checked against the springs and curves above, not against a recording of a layout change on a Mac.
  - **Cost** (release, CPU, the app's own work for a frame, against the build before, which did not animate these):

    | 500 rows | nothing moving | on the way, one moving | all moving | first frame of the change |
    |---|---|---|---|---|
    | buttons in a stack | 3.70 ms (+3%) | 3.79 ms (+4%) | 3.81 ms (+4%) | 7.98 ms (+7%) |
    | a list that selects | 2.52 ms (+4%) | 2.62 ms (+7%) | 2.68 ms (+10%) | 5.98 ms (+18%) |

    (The first frame of a change is two passes.)
  - **Gaps:** text is aligned in the width it will have; a selected row slides with its highlight, which macOS may
    move at once (unverified); rows of a grouped form, cells of a grid and untagged rows are no containers, so what
    comes into one of those on its way comes where it ends. A scroll view's offset is taken out of every view's
    place, so a `.transaction` with a constant animation moves no view as it is scrolled; the offset itself still
    springs when that `.transaction` is outside the scroll view.
- **Not animated:** a grouped form's boxes, a list's alternate row backgrounds, sheet and popover panels and the
  toolbar's and split view's own backgrounds change at once, as do gradients, images, corner radii and
  fonts; `blendDuration` is ignored; a view on its way out is drawn over any sheet that is up, and does not move with
  the stack it left. A view with no `.transition` that comes or goes with an `if`, `switch`, `ForEach` or `.id()`
  fades, except one with `matchedGeometryEffect`, a `Section`, a `GridRow` or a tab, which come and go at once. That
  SwiftUI fades it out too is assumed (only the way in is recorded). A `List`'s rows fade here; what macOS does with
  them was not checked.
- **Scrolling to a view:** `ScrollViewReader`'s `scrollTo` finds a view by `.id()` or its `ForEach` element's id and
  moves every scroll view around it (with no anchor, as little as shows it), along the animation inside
  `withAnimation`. Lazy stacks are made whole, so a view far out of sight is found too. It is made to SwiftUI's
  documented behavior; no recording checks it, nor how SwiftUI treats scroll views around the nearest one.
- **Scroll position:** `onScrollGeometryChange`, `onScrollPhaseChange` and `defaultScrollAnchor` work, on the
  first scroll view found under them; neither they nor the anchor pass into scroll views nested in that one
  (unverified on a Mac). As on macOS 27.2, the geometry's action runs once at the first layout, with the old and the
  new value both the current one; the phases' action does not. The phases are `interacting` (from a wheel's notch until
  0.15 s pass without one), `animating` and `idle`; a wheel says nothing of `tracking` or `decelerating`, and there
  is no `velocity`. `ScrollGeometry.contentInsets` is always zero. An offset that an anchor or a shorter content
  moves goes by the animation in force. Of this only the first layout's call is checked against a Mac.
- **Does nothing, silently:** `dropDestination` (never called: the host delivers no drags), `mask`, `textSelection`,
  `listStyle`, `formStyle`, `contentShape`, `contentTransition`, `symbolEffect`, `allowsHitTesting`, `monospacedDigit`,
  `searchable`'s `placement`, `.toolbar` outside a `NavigationSplitView` (its items are not drawn), a toolbar item
  placed for the `keyboard`, `keyboardShortcut` on what holds no button and `onSubmit` on what holds no field.
- **Limits:** one window at a time (the clipboard, "show in file manager" and appearance hooks are the latest
  window's); one view value placed twice shares its `@State`; a Foundation `Timer` set while nothing else happens waits
  for the next input or change; SVG drawings from the symbol provider read `M L H V C A Z` only and stop, saying so on
  standard error, at anything else; `scaleEffect` scales what is painted, not what is hit, clipped or an AppKit view
  placed; `fileImporter`'s content types only choose between folders and files. Not tried on Apple platforms, where some
  of its stand-ins for Foundation's types are likely to clash.
- **Glass and materials:** `glassEffect` (`.regular`, `.clear`), the `Material` styles, menu and popover panels and the
  toolbar's capsule blur and recolor what the window drew under them (in Display P3, as the Mac's screen does), and glass
  bends it near the edge. `.blur(radius:)`
  and `RadialGradient` are real. **They are not yet within any limit that holds everywhere** (below). The pictures and
  scripts behind every number here are in tango's `tasks/mac/glass-probe/` and `tasks/linux/glass-timing/`.
  - **Cost:** on the CPU the filtering is done again each time the window is drawn: at 1x, 0.15 ms for a 44 pt round
    button, 1.9 ms for a 700 by 36 pt bar, 4 ms for 600 by 90 pt, 15 ms for a 660 by 690 pt menu. On a graphics card
    it is shaders (`09-card-effects`). One frame of Tango's Welcome window (1000 by 578) with its carousel moving, 4
    glass surfaces, median time to draw and present it in the host, before that patch and with it, over several runs
    on a loaded machine: CPU bitmap 41 to 43 ms and 40 to 50 ms; RTX 5080 56 ms and 1.7 to 2.3 ms; a Ryzen's graphics
    77 to 88 ms and 4.4 to 4.6 ms; llvmpipe 107 to 125 ms and 27 to 39 ms. These leave out the app's own work before the list reaches the host. A window that does not
    change draws nothing. Display P3 (`11-display-p3`) puts the whole canvas in it, glass included: Welcome's median to
    draw and present, over four interleaved runs each of the host with and without it (each with the app built over it,
    `tasks/linux/glass-timing/run.sh`): RTX 5080 1.8 to 2.1 ms (1.9 to 2.1 before), CPU 42.2 to 43.9 ms (46.2 to 47.3 before:
    two builds of the app, so the CPU's two are not a measure of the patch, only of its not costing more). The glass's,
    blur's and backdrop's boxes in half floats cost nothing that shows (1.8 to 2.2 ms with them in 8 bits, the same runs).
  - **A blur's radius** is its Gaussian's standard deviation in macOS 27.2's own renders for `.blur(radius:)` (10 fits
    10.0 pt), a shadow (10 fits 10.0), the materials (60 fits 54 to 62 pt; ultra thick in light is too faint to fit)
    and the sharp part of `.regular` glass (5 fits 5.5 to 6). `.clear` does not follow it: SwiftUI asks 5.56 and the
    pictures need about 10 and 20 pt, so its blurs are only fitted.
  - **Fit.** The recipe was fitted to the Mac's offscreen renders over flat, checkered, striped and edged backdrops. A
    limit of 99.5% within 8/255 was set afterwards, from those same pictures, on each surface's face only (inside the
    bent rim: a quarter of a 44 pt circle, 44% of an 80 pt capsule, 97% of a material) and without the striped
    backdrops. Even so a 24 pt capsule (10/255), a 44 pt circle (15) and a 140 pt pane (22) miss it. Whole surfaces,
    rim included, reach 83/255 over stripes.
  - **Held out.** Pictures of the Mac's screen, taken afterwards. Glass over gray content comes out pixel for pixel as
    offscreen (and the same in P3 and sRGB, within 1). Over saturated colors it did not: the screen does the color math
    in Display P3, and the adapters did in sRGB, up to 95/255 off (the pictures were taken on the Mac whose built-in
    display is a Liquid Retina XDR, M2 Max; they do not record the display). They do it in P3 now (`11-display-p3`), and over the
    striped backdrop, at the 99.5th percentile, `.clear` is within 7 (light) and 9 (dark) of 255, `.regular` 9 (light)
    and 26 (dark), light materials 8 to 17; they were 45 and 46, 36 and 69, and 15 to 45. With an exact Gaussian in place of the
    host's three box passes, the same recipe is within 4, 5 and 6 for `.clear` and light `.regular`: the rest is the
    box blur's tails. The Mac's offscreen renders, which were taken in sRGB, now differ more over stripes (`.regular` light 9 to 36); the same
    renders in Display P3 (`CARenderer`'s `kCARendererColorSpace`) are the screen's, 0/255 apart for glass.
    Materials carry a tint from the desktop (7 to 11/255 over neutral backdrops, 19 for `.bar` in dark).
  - **Popovers and menus** are glass on macOS 27, and are drawn as that (`Backdrop.panel`): two blurs, the nearer
    lifted toward the lighter (light) or darker (dark) of the two and mixed, then levels with a curve of their own, in P3,
    fitted to an empty `NSPopover` and `NSMenu` (`tasks/mac/glass-probe/fit_panels.py`). **No picture is held out: the
    numbers were fitted to the pictures they are scored on.** Over the face (20 pt in from the edge), at the 99.5th
    percentile of 255, over checker, edge and stripes: popover light 1, 4, 19 and dark 1, 4, 22, and left out in turn
    (fitted to the other two) 3, 4, 19 and 3, 4, 23, so it generalises; menu light 7, 5, 19 and dark 9, 11, 30, left out
    7, 5, 18 and 11, 12, 32. The menu has two numbers searched (`.regular`'s second blur and lift are kept; a fit of
    all four put its stripes at 16 in-sample and 29 left out, light, and 27 and 43 dark: fitted to the stripes), and
    its saturation was chosen on the stripes, so **its stripes number is not a result**. Flat black, gray and white
    are within 2. The editor's library popover over its graph (fitted to nothing of it, but its saturation was chosen
    with it in view): 8 and 6 (median 1). Not fitted: the rim (a whole panel with its edge reaches 21 to 219 at single
    pixels), and the dark menu, whose levels follow how bright the backdrop is around it (over the black half of an
    edge it is 40 where flat black gives 32).
  - **Not drawn:** the bleed (tried, it did not bring the edge closer), the highlight around the edge, `.clear`'s inner
    shadow, the vibrancy of words on glass, `Glass.tint` and `interactive`, merging in a `GlassEffectContainer`, and
    adapting to how bright the backdrop is. The bend is weaker than the amount macOS gives its filter, which at the rim
    of `.regular` matches the pictures worse (6.1 to 8.2 against 4.6 to 6.4 of 255); for `.clear` the two are alike.
  - A Mac's window, sidebar and title bar materials show the desktop behind the window, which a Wayland client cannot
    see, so they are opaque colors here.
- **Buttons:** bordered ones are sized as macOS 27 sizes them, label and padding, and take `buttonBorderShape`.
  `ButtonBorderShape` is not a `Shape` or `InsettableShape` here, so there is no `.buttonBorder`. `.controlSize(.mini)`
  sets words in the 11 pt face where the Mac's are 9 pt, so a mini button is 3 pt taller. The heights of glass buttons
  are not checked against a Mac: tango's chat footer button (a 32 pt circle) and pane header buttons (circles of
  about 20.5 pt) have no recording or picture. A stepper has the Mac's room; its look is written from memory.
- **Corners:** `.continuous` (the default, as Apple's) is Apple's curve in shapes, `Path` and `CALayer`, one outline
  for all (`OoidgetCoreGraphics/Corners.swift`). Bordered buttons and fields are drawn with it too, which is assumed:
  no AppKit bezel has been measured on macOS 27. A corner with less than 1.53 radii in half the shorter side is
  circular, where Apple switches or blends is not measured. `Capsule` therefore stays circular, having no room for the
  curve; what Apple's draws for a capsule with a style is not measured either. The curve is checked against `CALayer`'s
  and the known table of its points, not yet against a picture from a Mac. Menus, popovers, sheets and view shadows are
  circular still.
- **Stands in:** the spinner is still; no scroll bars;
  a security-scoped URL grants nothing (`false`); `openWindow` only says on stderr that it cannot;
  the clipboard is written to the system's but read only for what this process wrote; fonts are Inter and JetBrains
  Mono (from `OOIDGET_ADAPTER_FONTS` or the system's); a symbol with no drawing is a crossed box.
- **Keychain:** generic passwords (`SecItemAdd`, `Update`, `CopyMatching`, `Delete`) in the desktop's secret service,
  through libsecret (needed to build on Linux), each found by its service and account. A call says success only once the
  service shows what was asked: with no service it is `errSecNotAvailable`, a locked keyring that stays locked
  `errSecInteractionNotAllowed`, a dismissed prompt a failure too. A locked keyring shows the desktop's own prompt, and
  the call waits for it. `SecItemUpdate` changes the value, label, accessibility and synchronising attributes, keeps
  the label when none is given, and refuses (`errSecParam`) any other attribute rather than ignore it.
- **Fitted to macOS 27** (against offscreen dumps of one real window and a table of its metrics): system colours, line
  heights, the width of every line of the system face (from what a Mac gives for each character and pair, `SystemWidths`;
  the rounded and serif designs are set as the plain one, and letters' shapes are Inter's), text frames (half points, a wrapped line's trailing space), and the
  measures of grouped forms and their headers, sidebar lists and their selected row's weight, search fields, labels,
  bordered buttons, switches (at each control size, the mini one in a form), segmented controls (within a point; a
  `.mini` one is 6 points wider, as its words are set in the small 11 pt face where the Mac's are 9 pt) and empty views.
  A symbol takes the room its `SymbolDrawing.sizes`
  give at the nearest point size (the app measures them where the real symbol is; numbers only), else a square of the
  font's size. A drawing that has its `strokedBox`/`filledBox` (its shapes' extent on its grid) and the real symbol's `inks` (image, ink
  box and alignment rect per point size) is scaled so that its ink, stroke included, has the area of the real
  symbol's at the nearest measured size, scaled by the ratio of the squares (a line of text's height, 1.2 times the size, rounded; between two
  measured sizes the nearer is scaled, not interpolated), and is put where the real ink is in the alignment rect SwiftUI
  lays out by (an AppKit symbol image: in its image), so a badge overhangs as the real one does. Its strokes are a
  regular symbol's, 0.09 of the point size (measured: 1.1 pt at 12 and 13, 3.2 at 36), not the grid's 2 units scaled; a label's symbol stands in a column of a form or sidebar as a Mac sets it. A document window's toolbar
  titles it with its file's name. A split view's toolbar is laid out by placement as macOS 27 does it (the sidebar's
  items and its toggle over the sidebar, ending by its edge, where its `.navigation` items go too, which is unmeasured;
  where the principal items are centred, 3 points past the detail's middle, is a fitted number and no known rule; no
  overflow menu when they do not fit: in a window narrower than its items the trailing ones draw over the title;
  `accessoryBar` items are drawn with the trailing ones). A `Toggle` there (automatic or `.button` style) is an icon
  button, its symbol alone in a pill filled with the tint while on; an inactive Mac window's grey fill is not drawn
  (`.tint` does not color switches, checkboxes, `.button` toggles outside a toolbar, prominent buttons or focus rings,
  which stay in the accent). Everything else (selection, menus' measures, alerts, focus rings, checkboxes, pop-ups) is
  written from memory and fitted to nothing. So are a `Menu` button's paddings, none of them measured on a Mac: 10 pt
  each side of the label (7 in a toolbar), 24 pt after it with the indicator (19 in a toolbar, fitted to the 42 pt add
  menu of tango's `tasks/mac/windows/r12`), and 12 pt for the indicator of one with no chrome.
- **Speed** (release, input to the window holding its new list, painting apart): about 4 ms a change in a window of
  some tens of controls; about 3 ms with 500 flat buttons in a scroll view; about 1 ms with 500 AppKit views drawing a
  box each. Every change resolves the whole SwiftUI view and draws every AppKit view.

Licence: MIT ([LICENSE](LICENSE)), copyright (c) 2026 Ooidget Contributors.
