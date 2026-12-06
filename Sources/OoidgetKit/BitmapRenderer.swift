#if canImport(OoidgetCoreGraphics)
    import COoidgetApp
    import Foundation
    import OoidgetCoreGraphics

    /// Core Graphics' bitmaps (the adapters', where Apple's is absent) drawn by the host's canvas, as windows are: an
    /// app installs it as it starts (host/patches/04). Over a host without the call, bitmaps are not made.
    enum BitmapRenderer {
        private typealias DrawPixels =
            @convention(c) (
                OpaquePointer?, UnsafePointer<UInt8>?, Int, Int32, Int32, Int32, UnsafeMutablePointer<UInt8>?, Int32,
                Int32, Int32, Int32, Int32
            ) -> Int32
        private static let drawPixels = hostSymbol("oo_app_draw_list_pixels", as: DrawPixels.self)
        private typealias LineMetrics =
            @convention(c) (
                OpaquePointer?, UnsafePointer<CChar>?, Float, Int32, Int32, UnsafeMutablePointer<Float>?,
                UnsafeMutablePointer<Float>?
            ) -> Int32
        private static let lineMetrics = hostSymbol("oo_app_line_metrics", as: LineMetrics.self)

        /// The app whose canvas draws them, while it lives.
        private final class Owner: @unchecked Sendable {
            let lock = NSLock()
            var handle: OpaquePointer?
        }
        private static let owner = Owner()

        static func install(_ handle: OpaquePointer) {
            guard let drawPixels else { return }
            owner.lock.withLock { owner.handle = handle }
            let owner = owner
            // (text as the host sets it, for what lays out words with no window: Quartz Core's text layers)
            let lineMetrics = lineMetrics
            _CGText.install(
                width: { text, family, size, weight, italic in
                    owner.lock.withLock {
                        owner.handle.flatMap { DrawListHost.width($0, text, family, size, weight, italic) }
                    }
                },
                line: { family, size, weight, italic in
                    owner.lock.withLock {
                        guard let handle = owner.handle, let lineMetrics else { return nil }
                        var baseline: Float = 0
                        var height: Float = 0
                        let done = lineMetrics(
                            handle, family, Float(size), Int32(weight), italic ? 1 : 0, &baseline, &height)
                        return done != 0 ? (Double(baseline), Double(height)) : nil
                    }
                })
            _CGRasterizer.draw = { list, width, height, bytesPerRow, pixels, format, region in
                // (the host refuses sizes past its limits: these only keep the numbers whole)
                guard bytesPerRow <= Int(Int32.max), width <= 16384, height <= 16384 else { return false }
                // (held for the call: the app is not freed while its canvas draws. The host has a lock of its own, for
                //  what its canvases share; this one is for the app's lifetime)
                return owner.lock.withLock {
                    guard let handle = owner.handle else { return false }
                    return list.withUnsafeBufferPointer {
                        drawPixels(
                            handle, $0.baseAddress, $0.count, Int32(width), Int32(height), Int32(bytesPerRow),
                            pixels.assumingMemoryBound(to: UInt8.self), format == .bgraPremultiplied ? 1 : 0,
                            Int32(region.x), Int32(region.y), Int32(region.width), Int32(region.height)) != 0
                    }
                }
            }
        }

        /// The app going: bitmaps made with it draw nothing more, and none are made until another starts.
        static func uninstall(_ handle: OpaquePointer) {
            owner.lock.withLock {
                guard owner.handle == handle else { return }
                owner.handle = nil
                _CGRasterizer.draw = nil
                _CGText.install(width: nil, line: nil)
            }
        }
    }
#endif
