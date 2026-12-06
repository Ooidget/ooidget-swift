# Changelog

Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). The package is not versioned by tags yet; this is its
first release.

## 0.1.0

First public version.

### Added

- `OoidgetKit`: the host in Swift (`Application`, `Window`, `JSON`), the app loop (`Screen`, `ScreenStack`,
  `ScreenWindow`), `KitList`, `UIThread`, resources and bundle tokens, screens drawn into PNGs, file dialogs and
  timers, `Window.replaceBundle`, `Window.sendInput` and draw-list slots (with the host patches).
- `OoidgetViews`: components said in Swift.
- `OoidgetTesting`: `SharedApplication`, `HostDrive`, `StoredPNG`, `TemporaryFolder`.
- `build.sh`, `tools/pack.mjs` and `tools/swift-types.mjs`: build, test, run and install an app; pack its UI; Swift
  types from components' interfaces.
- Adapters under Apple's names, over one draw-list slot per window: `AppKit` (windows, views, events, drawing),
  `SwiftUI` (laid out and drawn here), `Security` (generic passwords over libsecret) and `UniformTypeIdentifiers`.
- Host patches to ooidget-native in `host/patches`, applied by `host/patched.sh`.
- `Examples/Hello`.

### Known limits

- Linux (Wayland) and macOS only; no Windows script.
- The adapters are early: what real screens needed, fitted to macOS 27 where measured (README, "Adapters").
- `scaleEffect` scales painting only: hit testing, clipping and AppKit views are not scaled.
- `SecItemAdd` is a check and then a store: two processes adding the same item at once can both succeed.
