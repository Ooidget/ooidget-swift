// Apple's module name over OoidgetSwiftUI, so that source saying `import SwiftUI` builds unchanged. Package.swift builds
// this target only where Apple's SwiftUI does not exist, or when asked for (OOIDGET_APPLE_ADAPTERS=1).
@_exported public import OoidgetSwiftUI
