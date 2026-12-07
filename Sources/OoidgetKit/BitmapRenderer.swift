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
        private typealias ListAsset =
            @convention(c) (OpaquePointer?, UnsafePointer<CChar>?, UnsafePointer<UInt8>?, Int) -> Int32
        private static let listAsset = hostSymbol("oo_app_list_asset", as: ListAsset.self)

        private typealias Decode =
            @convention(c) (
                UnsafePointer<UInt8>?, Int, UnsafeMutablePointer<Int32>?, UnsafeMutablePointer<Int32>?,
                UnsafeMutablePointer<UnsafeMutablePointer<UInt8>?>?
            ) -> Int32
        private typealias Encode =
            @convention(c) (
                UnsafePointer<UInt8>?, Int32, Int32, Int32, Int32, Int32,
                UnsafeMutablePointer<UnsafeMutablePointer<UInt8>?>?,
                UnsafeMutablePointer<Int>?
            ) -> Int32
        private typealias Free = @convention(c) (UnsafeMutableRawPointer?) -> Void
        private static let decodeImage = hostSymbol("oo_image_decode", as: Decode.self)
        private static let encodeImage = hostSymbol("oo_image_encode", as: Encode.self)
        private static let free = hostSymbol("oo_free", as: Free.self)

        /// Pictures as the host decodes and encodes them (host/patches/05), for Core Graphics' images.
        private static func installCodec() {
            guard let decodeImage, let encodeImage, let free else { return }
            _CGCodec.install(
                decode: { bytes in
                    var (width, height): (Int32, Int32) = (0, 0)
                    var pixels: UnsafeMutablePointer<UInt8>?
                    let done = bytes.withUnsafeBytes {
                        decodeImage($0.bindMemory(to: UInt8.self).baseAddress, bytes.count, &width, &height, &pixels)
                    }
                    guard done != 0, let pixels else { return nil }
                    defer { free(pixels) }
                    let count = Int(width) * Int(height) * 4
                    return _CGCodec.Decoded(
                        width: Int(width), height: Int(height),
                        rgba: Array(UnsafeBufferPointer(start: pixels, count: count)))
                },
                encode: { rgba, width, height, format, quality in
                    var out: UnsafeMutablePointer<UInt8>?
                    var length = 0
                    let done = rgba.withUnsafeBufferPointer {
                        encodeImage(
                            $0.baseAddress, Int32(width), Int32(height), Int32(width * 4), format.rawValue,
                            Int32(quality),
                            &out, &length)
                    }
                    guard done != 0, let out else { return nil }
                    defer { free(out) }
                    return Data(bytes: out, count: length)
                })
        }

        /// The app whose canvas draws them, while it lives.
        private final class Owner: @unchecked Sendable {
            let lock = NSLock()
            var handle: OpaquePointer?
            /// The pictures the app has been given, by name.
            var given: Set<String> = []
        }
        private static let owner = Owner()

        static func install(_ handle: OpaquePointer) {
            installCodec()
            guard let drawPixels else { return }
            owner.lock.withLock {
                owner.handle = handle
                owner.given = []
            }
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
            let listAsset = listAsset
            _CGRasterizer.draw = { list, width, height, bytesPerRow, pixels, format, region, pictures in
                // (the host refuses sizes past its limits: these only keep the numbers whole)
                guard bytesPerRow <= Int(Int32.max), width <= 16384, height <= 16384 else { return false }
                // (held for the call: the app is not freed while its canvas draws. The host has a lock of its own, for
                //  what its canvases share; this one is for the app's lifetime)
                return owner.lock.withLock {
                    guard let handle = owner.handle else { return false }
                    // (a picture the list names that the app has not had: its file goes first)
                    for name in pictures where !owner.given.contains(name) {
                        guard let file = _CGPictures.file(named: name), let listAsset else { continue }
                        let taken = file.withUnsafeBytes {
                            listAsset(handle, name, $0.bindMemory(to: UInt8.self).baseAddress, file.count)
                        }
                        if taken != 0, !_CGPictures.isLive(name) { owner.given.insert(name) }
                    }
                    // (a live picture is another by the next drawing: the app does not keep it)
                    defer {
                        for name in pictures where _CGPictures.isLive(name) { _ = listAsset?(handle, name, nil, 0) }
                    }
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
                _CGCodec.install(decode: nil, encode: nil)
            }
        }
    }
#endif
