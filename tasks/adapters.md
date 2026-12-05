# Adapters

Modules under Apple's framework names (`SwiftUI` first) over Ooidget: README.md, "Adapters".

The plan (inventory, design, host gaps, milestones, kill criteria, open decisions) is kept with the first consumer, in
the Tango repository: `tasks/adapters.md` there. The modules here stay generic, with nothing of a consumer in them.

Two engines stand beside each other: the component tree's (`OoidgetSwiftUI`, the default) and the draw list's
(`OoidgetDrawnUI`, `OOIDGET_ADAPTERS=drawn`), which carries the plan from here; `View.swift` and `MainQueue.swift` are
shared by link. Removing the first, and the switch with it, is the owner's call.
