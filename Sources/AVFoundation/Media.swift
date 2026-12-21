// Video files' pictures (COoidgetMedia: the system's FFmpeg) and the player that gives them as it plays.
import AppKit
import COoidgetMedia
import CoreVideo
import Foundation
import IOSurface
import OoidgetCoreGraphics
import QuartzCore

/// One file's video, read from any thread.
final class MediaReader: @unchecked Sendable {
    private let media: OpaquePointer
    private let info: OoMediaInfo

    init?(url: URL) {
        guard url.isFileURL else { return nil }
        var info = OoMediaInfo()
        var why = [CChar](repeating: 0, count: 128)
        guard let media = oomedia_open(url.path, &info, &why, why.count) else { return nil }
        self.media = media
        self.info = info
    }
    deinit { oomedia_close(media) }

    /// Times this close show the same frame, or one next to it.
    var tolerance: Double { max(info.frameDuration, 0.001) * 1.5 }

    func cancel() { oomedia_cancel(media) }

    var duration: CMTime {
        info.duration > 0 ? CMTime(seconds: info.duration, preferredTimescale: 600) : .invalid
    }
    /// The size its frames are given at: the video's, made to fit within `most` when that has a size.
    func size(within most: CGSize) -> (width: Int, height: Int) {
        var scale = 1.0
        if most.width > 0 { scale = min(scale, Double(most.width) / Double(info.width)) }
        if most.height > 0 { scale = min(scale, Double(most.height) / Double(info.height)) }
        return (
            max(1, Int((Double(info.width) * scale).rounded())), max(1, Int((Double(info.height) * scale).rounded()))
        )
    }

    /// The time of the frame showing at `seconds`, without drawing it.
    func frameTime(at seconds: Double) -> Double? {
        let time = oomedia_frame(media, seconds, nil, 0, 0, 0)
        return time < 0 ? nil : time
    }

    /// The frame showing at `seconds`, drawn into a surface of its size.
    func draw(at seconds: Double, into surface: IOSurface) -> Double? {
        let time = oomedia_frame(
            media, seconds, surface.baseAddress.assumingMemoryBound(to: UInt8.self), Int32(surface.width),
            Int32(surface.height), Int32(surface.bytesPerRow))
        guard time >= 0 else { return nil }
        surface._contentsChanged()
        return time
    }

    func image(at seconds: Double, within most: CGSize) -> (image: CGImage, time: Double)? {
        let size = size(within: most)
        let row = size.width * 4
        var pixels = [UInt8](repeating: 0, count: row * size.height)
        let time = pixels.withUnsafeMutableBufferPointer {
            oomedia_frame(media, seconds, $0.baseAddress, Int32(size.width), Int32(size.height), Int32(row))
        }
        guard time >= 0 else { return nil }
        let info = CGBitmapInfo(
            rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
        let image = CGImage(
            width: size.width, height: size.height, bytesPerRow: row, bitmapInfo: info,
            colorSpace: CGColorSpace(name: CGColorSpace.sRGB), pixels: pixels)
        return (image, time)
    }
}

/// A player's video frames, as surfaces. They are decoded off the main thread: a time is asked about
/// (`hasNewPixelBuffer`), and once its frame is decoded the answer is yes, as a Mac's output answers when it has one.
public final class AVPlayerItemVideoOutput: NSObject, @unchecked Sendable {
    fileprivate weak var item: AVPlayerItem?
    private let decoding = DispatchQueue(label: "ooidget.video-output")
    private let lock = NSLock()
    /// The time last asked about, whether it is being decoded, the frame ready to be copied and the time of the last
    /// one decoded. (under `lock`)
    private var wanted: Double?
    private var busy = false
    private var ready: (surface: IOSurface, time: Double)?
    private var decoded: Double?
    private var readyFor = 0.0
    /// The surfaces frames are drawn into in turn: one given stays as it was for the next three. (the queue's own)
    private var surfaces: [IOSurface] = []
    private var turn = 0

    public init(pixelBufferAttributes: [String: Any]?) { super.init() }

    public func itemTime(forHostTime hostTimeInSeconds: CFTimeInterval) -> CMTime {
        CMTime(seconds: item?.player?.time(atHost: hostTimeInSeconds) ?? 0, preferredTimescale: 60000)
    }

    /// Whether a frame not yet copied is ready; the frame showing at `itemTime` is decoded for a later asking.
    public func hasNewPixelBuffer(forItemTime itemTime: CMTime) -> Bool {
        guard let media = item?.media, itemTime.seconds.isFinite else { return false }
        let (start, isReady) = lock.withLock {
            // (a frame ready for another time than this is not this one's)
            if let ready, abs(readyFor - itemTime.seconds) > media.tolerance,
                abs(ready.time - itemTime.seconds) > media.tolerance
            {
                self.ready = nil
                decoded = nil
            }
            wanted = itemTime.seconds
            let start = !busy
            busy = true
            return (start, ready != nil)
        }
        if start { decoding.async { self.decode(media) } }
        return isReady
    }

    public func copyPixelBuffer(forItemTime itemTime: CMTime, itemTimeForDisplay: UnsafeMutablePointer<CMTime>?)
        -> CVPixelBuffer?
    {
        let frame = lock.withLock {
            defer { ready = nil }
            return ready
        }
        guard let frame else { return nil }
        itemTimeForDisplay?.pointee = CMTime(seconds: frame.time, preferredTimescale: 60000)
        return CVPixelBuffer(_surface: frame.surface)
    }

    /// Calls `done` once the frame showing at `time` is ready to be copied, or cannot be: a seek ends then.
    func prepare(at time: Double, _ done: @escaping @Sendable () -> Void) {
        guard item?.media != nil else { return done() }
        _ = hasNewPixelBuffer(forItemTime: CMTime(seconds: time, preferredTimescale: 60000))
        // (after the decoding that asking started, on the same queue)
        decoding.async(execute: done)
    }

    /// Decodes for the latest time asked about until there is no newer one.
    private func decode(_ media: MediaReader) {
        while true {
            let asked: Double? = lock.withLock {
                defer { wanted = nil }
                if wanted == nil { busy = false }
                return wanted
            }
            guard let asked else { return }
            // (the frame already decoded costs little to find again)
            guard let time = media.frameTime(at: asked), lock.withLock({ decoded }) != time,
                let surface = nextSurface(media), let drawn = media.draw(at: asked, into: surface)
            else { continue }
            // (offered only if no other time has been asked about meanwhile: an app that stops asking at the first
            //  frame would be left with this one)
            lock.withLock {
                if let newer = wanted, abs(newer - asked) > 0.001 { return }
                (decoded, ready, readyFor) = (drawn, (surface, drawn), asked)
            }
        }
    }

    private func nextSurface(_ media: MediaReader) -> IOSurface? {
        let size = media.size(within: CGSize(width: 2048, height: 2048))
        if surfaces.first?.width != size.width || surfaces.first?.height != size.height { surfaces = [] }
        if surfaces.count < 5 {
            let made = IOSurface(properties: [
                .width: size.width, .height: size.height, .bytesPerElement: 4, .pixelFormat: kCVPixelFormatType_32BGRA,
            ])
            if let made { surfaces.append(made) }
            turn = surfaces.count - 1
            return made
        }
        turn = (turn + 1) % surfaces.count
        return surfaces[turn]
    }
}

/// One video to be played: opened off the main thread, then `status` says whether it can be (observe it).
public final class AVPlayerItem: NSObject, @unchecked Sendable {
    public enum Status: Int, Sendable {
        case unknown = 0
        case readyToPlay, failed
    }
    public private(set) var status = Status.unknown
    private(set) var media: MediaReader?
    weak var player: AVPlayer?
    public var duration: CMTime { media?.duration ?? .invalid }
    /// (backwards, an app seeks to each time itself)
    public var canPlayReverse: Bool { false }

    public init(url: URL) {
        super.init()
        let asset = AVURLAsset(url: url)
        Task.detached { [weak self] in
            let media = asset.media
            await MainActor.run {
                guard let self else { return }
                self.media = media
                self.status = media == nil ? .failed : .readyToPlay
                self._notify(\.status)
            }
        }
    }
    private(set) var outputs: [AVPlayerItemVideoOutput] = []
    public func add(_ output: AVPlayerItemVideoOutput) {
        output.item = self
        outputs.append(output)
    }
}

/// Where a video is as time goes: it moves with the host's clock at `rate`, from where it was last put. No sound is
/// played; `isMuted` and `volume` are kept.
public final class AVPlayer: NSObject, @unchecked Sendable {
    public enum ActionAtItemEnd: Int, Sendable {
        case advance = 0
        case pause, none
    }
    public var actionAtItemEnd = ActionAtItemEnd.pause
    public var automaticallyWaitsToMinimizeStalling = true
    public var isMuted = false
    public var volume: Float = 1
    private var item: AVPlayerItem?
    /// The video's time at the host's time `since`.
    private var from = 0.0
    private var since = CACurrentMediaTime()
    private var speed: Float = 0

    public var rate: Float {
        get { speed }
        set {
            let now = CACurrentMediaTime()
            from = time(atHost: now)
            since = now
            speed = newValue.isFinite ? newValue : 0
        }
    }

    public init(playerItem: AVPlayerItem?) {
        super.init()
        item = playerItem
        playerItem?.player = self
    }

    public convenience init(url: URL) {
        self.init(playerItem: AVPlayerItem(url: url))
    }

    func time(atHost host: Double) -> Double {
        let moved = from + (host - since) * Double(speed)
        let end = item?.duration.seconds ?? .nan
        return max(0, end.isFinite ? min(moved, end) : moved)
    }

    public func currentTime() -> CMTime {
        CMTime(seconds: time(atHost: CACurrentMediaTime()), preferredTimescale: 60000)
    }
    public func play() { rate = 1 }
    public func pause() { rate = 0 }
    public func replaceCurrentItem(with item: AVPlayerItem?) {
        self.item?.player = nil
        self.item = item
        item?.player = self
        from = 0
        since = CACurrentMediaTime()
    }
    public func seek(
        to time: CMTime, toleranceBefore: CMTime, toleranceAfter: CMTime,
        completionHandler: @escaping @Sendable (Bool) -> Void
    ) {
        seek(to: time)
        // (done when the frame there is ready, as a Mac's is: told once the caller has gone on)
        let told: @Sendable () -> Void = { Task { @MainActor in completionHandler(true) } }
        if let output = item?.outputs.first, item?.media != nil {
            output.prepare(at: self.time(atHost: CACurrentMediaTime()), told)
        } else {
            told()
        }
    }
    public func seek(to time: CMTime) {
        let seconds = time.seconds
        from = seconds.isFinite ? max(seconds, 0) : 0
        since = CACurrentMediaTime()
    }
}
