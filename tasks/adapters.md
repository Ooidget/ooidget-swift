# Adapters

Modules under Apple's framework names (`SwiftUI`, `AppKit`, `Security`, `UniformTypeIdentifiers`) over Ooidget, so
that source written for Apple's frameworks builds and runs on a desktop that has none. README.md, "Adapters", says what
exists; this file says how it is built and what is still open.

## Design

- **One engine.** SwiftUI's views are resolved, laid out and drawn by this package (`OoidgetDrawnUI`) into a *draw
  list*: a flat list of canvas calls (paths, fills, strokes, shadows, text, clips, transforms) in bytes. An earlier
  engine that emitted an Ooidget component tree was removed: the draw list keeps layout, hit testing and state in
  Swift, and leaves the host only to paint.
- **AppKit is the base.** `OoidgetAppKit` has windows, views, the responder chain, events and drawing under AppKit's
  names. A window is one host window with one slot, filled each frame with the draw list of its view tree.
  `NSHostingView` hosts a SwiftUI view on that base, and `NSViewRepresentable` puts an AppKit view among a SwiftUI
  view's parts, so the two nest both ways.
- **Neutral names first.** Each adapter is a target named for what it does (`OoidgetDrawnUI`, `OoidgetAppKit`,
  `OoidgetSecurity`, `OoidgetUTType`) and a thin target under Apple's name that re-exports it. The Apple-named modules
  are products only where Apple has none (Linux), or with `OOIDGET_APPLE_ADAPTERS=1`.
- **Generic.** Nothing of an application is in these modules. An app supplies what is its own through hooks
  (`Symbols.provider` for symbol drawings, `_Desktop` for the clipboard and file manager).

## What the host has to give

The draw-list engine needs calls that ooidget-native does not have yet; `host/patches` adds them, and
`host/patched.sh` applies them to a copy of the two checkouts:

1. `01-slot-draw-list`: a slot filled with a draw list, the window's frame written as a PNG with no screen, text
   measured as a list draws it, the slot that has the keys from the start.
2. `02-window-input`: input given to a window as its window system gives it, for tests and checks with no one at it.
3. `03-live-bundle`: a window's bundle replaced with its focus and edit kept.

The aim is for each to land in ooidget-native and the patch to be deleted. Until then `Window.canReplaceBundle` and
`DrawListHost.isAvailable` say whether the host has them, and everything else builds and links over the stock host.

## Milestones

| | |
|---|---|
| Done | draw-list engine; SwiftUI views, state, bindings, `@Observable`, environment, stacks, forms, lists, navigation split view, sheets, alerts, menus, fields, file importer |
| Done | AppKit base: windows, views, events, tracking areas, first responder, drawing; hosting both ways |
| Done | Security (generic passwords over libsecret), UniformTypeIdentifiers |
| Open | animation and transitions (changes are at once), `mask`, text selection, drag and drop |
| Open | `scaleEffect` and other transforms for hit testing, clipping and AppKit views (they move painting only) |
| Open | more of AppKit: layers, images and text drawn by a view, controls, menus, cursors, view controllers |
| Open | Apple platforms (the adapters are not tried there; some stand-ins for Foundation's types are likely to clash) |

## Kill criteria

Drop an adapter, not the package, when:

- keeping it faithful to Apple's behaviour costs more than the screens it serves, measured by what real source needed
  last time it was touched; or
- the host's own widget set grows the same thing, so that the adapter only duplicates it.

## Open decisions

- Whether `Window.replaceBundle` (live bundle replacement) stays here: the adapters do not use it; it serves apps that
  make their interface as they run.
- Whether a Super key should set `.command` on events: the host reports Control, Shift and Alt only.
- Whether `SecItemAdd` can be made atomic: libsecret stores by replacing, so two processes adding the same item at once
  can both succeed.
