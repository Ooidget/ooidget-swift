// swift-format-ignore-file: AlwaysUseLowerCamelCase

// AVFoundation as far as it goes here: a video file's pictures are read (Media.swift: stills at a time, and a player
// that gives them as it plays, silently). Nothing else is behind it: no sound, no writing, no camera or microphone,
// nothing spoken. Every call that would start one of those says it could not (a nil, a thrown error, false), which is
// what the app shows as "not available". The types are the ones the app names, with the members it uses.
@_exported public import AppKit
public import CoreGraphics
@_exported public import CoreMedia
@_exported public import CoreVideo
public import Foundation
public import QuartzCore

public struct AVUnavailable: Error, CustomStringConvertible, Sendable {
    public var description: String { "Media is not available on this system." }
    public init() {}
}

// MARK: Names

public struct AVMediaType: Hashable, RawRepresentable, Sendable {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public static let video = AVMediaType(rawValue: "vide")
    public static let audio = AVMediaType(rawValue: "soun")
}
public struct AVFileType: Hashable, RawRepresentable, Sendable {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public static let mov = AVFileType(rawValue: "com.apple.quicktime-movie")
    public static let mp4 = AVFileType(rawValue: "public.mpeg-4")
}
public struct AVVideoCodecType: Hashable, RawRepresentable, Sendable {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public static let h264 = AVVideoCodecType(rawValue: "avc1")
    public static let hevc = AVVideoCodecType(rawValue: "hvc1")
}
public let AVVideoCodecKey = "AVVideoCodecKey"
public let AVVideoWidthKey = "AVVideoWidthKey"
public let AVVideoHeightKey = "AVVideoHeightKey"
public let AVFormatIDKey = "AVFormatIDKey"
public let AVSampleRateKey = "AVSampleRateKey"
public let AVNumberOfChannelsKey = "AVNumberOfChannelsKey"
public let AVEncoderAudioQualityKey = "AVEncoderAudioQualityKey"
public let AVEncoderBitRateKey = "AVEncoderBitRateKey"
public let kAudioFormatMPEG4AAC: UInt32 = 0x6161_6320
public enum AVAudioQuality: Int, Sendable {
    case min = 0
    case low = 32
    case medium = 64
    case high = 96
    case max = 127
}

// MARK: Assets

public struct AVAsyncProperty<Root, Value>: Sendable {
    let name: String
}
extension AVAsyncProperty where Root == AVAsset, Value == CMTime {
    public static var duration: AVAsyncProperty { AVAsyncProperty(name: "duration") }
}

public class AVAsset: NSObject, @unchecked Sendable {
    public func load<T>(_ property: AVAsyncProperty<AVAsset, T>) async throws -> T { throw AVUnavailable() }
    public func loadTracks(withMediaType mediaType: AVMediaType) async throws -> [AVAssetTrack] {
        throw AVUnavailable()
    }
}
public final class AVURLAsset: AVAsset, @unchecked Sendable {
    public let url: URL
    private let opened = NSLock()
    private var reader: MediaReader??
    /// The reader once open, behind a lock of its own: cancelling must not wait for an open.
    private let ready = NSLock()
    private var cancellable: MediaReader?
    public init(url: URL, options: [String: Any]? = nil) {
        self.url = url
        super.init()
    }
    /// The file's video, opened when first asked for; nil for no file, or one that is not read.
    var media: MediaReader? {
        opened.withLock {
            if let reader { return reader }
            let made = MediaReader(url: url)
            reader = .some(made)
            ready.withLock { cancellable = made }
            return made
        }
    }
    /// (not opened for this: with no reader there is nothing under way)
    func cancel() { ready.withLock { cancellable }?.cancel() }
    public override func load<T>(_ property: AVAsyncProperty<AVAsset, T>) async throws -> T {
        guard property.name == "duration", let media, let value = media.duration as? T else { throw AVUnavailable() }
        return value
    }
}
public final class AVAssetTrack: NSObject, @unchecked Sendable {}

public final class AVAssetImageGenerator: NSObject, @unchecked Sendable {
    /// (a video is always turned as its file says)
    public var appliesPreferredTrackTransform = false
    /// (the frame given is the one showing at the time asked for, whatever the tolerances)
    public var requestedTimeToleranceBefore = CMTime.positiveInfinity
    public var requestedTimeToleranceAfter = CMTime.positiveInfinity
    public var maximumSize = CGSize.zero
    private let asset: AVAsset
    public init(asset: AVAsset) {
        self.asset = asset
        super.init()
    }
    public func image(at requestedTime: CMTime) async throws -> (image: CGImage, actualTime: CMTime) {
        let seconds = requestedTime.seconds
        guard let media = (asset as? AVURLAsset)?.media, seconds.isFinite,
            let made = media.image(at: seconds, within: maximumSize)
        else { throw AVUnavailable() }
        return (made.image, CMTime(seconds: made.time, preferredTimescale: 600))
    }
    /// Ends the decoding under way for this generator's file.
    public func cancelAllCGImageGeneration() { (asset as? AVURLAsset)?.cancel() }
}

public final class AVAssetReaderTrackOutput: NSObject, @unchecked Sendable {
    public init(track: AVAssetTrack, outputSettings: [String: Any]?) { super.init() }
    public func copyNextSampleBuffer() -> CMSampleBuffer? { nil }
}
public final class AVAssetReader: NSObject, @unchecked Sendable {
    public init(asset: AVAsset) throws { throw AVUnavailable() }
    public func add(_ output: AVAssetReaderTrackOutput) {}
    public func startReading() -> Bool { false }
}

public final class AVAssetWriterInput: NSObject, @unchecked Sendable {
    public var expectsMediaDataInRealTime = false
    public var isReadyForMoreMediaData: Bool { false }
    public init(mediaType: AVMediaType, outputSettings: [String: Any]?) { super.init() }
    public func markAsFinished() {}
}
public final class AVAssetWriterInputPixelBufferAdaptor: NSObject, @unchecked Sendable {
    public var pixelBufferPool: CVPixelBufferPool? { nil }
    public init(assetWriterInput: AVAssetWriterInput, sourcePixelBufferAttributes: [String: Any]?) { super.init() }
    public func append(_ pixelBuffer: CVPixelBuffer, withPresentationTime presentationTime: CMTime) -> Bool { false }
}
public final class AVAssetWriter: NSObject, @unchecked Sendable {
    public enum Status: Int, Sendable {
        case unknown = 0
        case writing, completed, failed, cancelled
    }
    public var status: Status { .failed }
    public var error: (any Error)? { AVUnavailable() }
    public init(outputURL: URL, fileType: AVFileType) throws { throw AVUnavailable() }
    public func add(_ input: AVAssetWriterInput) {}
    public func startWriting() -> Bool { false }
    public func startSession(atSourceTime startTime: CMTime) {}
    public func finishWriting() async {}
    public func cancelWriting() {}
}

// MARK: Playback

public final class AVPlayerLayer: CALayer {
    public var player: AVPlayer?
    public var videoGravity = AVLayerVideoGravity.resizeAspect
}
public struct AVLayerVideoGravity: Hashable, RawRepresentable, Sendable {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public static let resizeAspect = AVLayerVideoGravity(rawValue: "AVLayerVideoGravityResizeAspect")
    public static let resizeAspectFill = AVLayerVideoGravity(rawValue: "AVLayerVideoGravityResizeAspectFill")
    public static let resize = AVLayerVideoGravity(rawValue: "AVLayerVideoGravityResize")
}

// MARK: Capture

public final class AVCaptureDevice: NSObject, @unchecked Sendable {
    public enum AuthorizationStatus: Int, Sendable {
        case notDetermined = 0
        case restricted, denied, authorized
    }
    /// Refused: there is no camera or microphone to allow.
    public class func requestAccess(
        for mediaType: AVMediaType, completionHandler handler: @escaping @Sendable (Bool) -> Void
    ) {
        handler(false)
    }
    public class func authorizationStatus(for mediaType: AVMediaType) -> AuthorizationStatus { .denied }
    public class func `default`(for mediaType: AVMediaType) -> AVCaptureDevice? { nil }
}
public final class AVCaptureDeviceInput: NSObject, @unchecked Sendable {
    public init(device: AVCaptureDevice) throws { throw AVUnavailable() }
}
public struct AVCaptureSessionPreset: Hashable, RawRepresentable, Sendable {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public static let photo = AVCaptureSessionPreset(rawValue: "AVCaptureSessionPresetPhoto")
    public static let high = AVCaptureSessionPreset(rawValue: "AVCaptureSessionPresetHigh")
}
public final class AVCaptureSession: NSObject, @unchecked Sendable {
    public var sessionPreset = AVCaptureSessionPreset.high
    public var isRunning: Bool { false }
    public func canAddInput(_ input: AVCaptureDeviceInput) -> Bool { false }
    public func canAddOutput(_ output: AVCapturePhotoOutput) -> Bool { false }
    public func addInput(_ input: AVCaptureDeviceInput) {}
    public func addOutput(_ output: AVCapturePhotoOutput) {}
    public func startRunning() {}
    public func stopRunning() {}
}
public final class AVCapturePhotoSettings: NSObject, @unchecked Sendable { public override init() { super.init() } }
public final class AVCapturePhoto: NSObject, @unchecked Sendable {
    public func fileDataRepresentation() -> Data? { nil }
}
public protocol AVCapturePhotoCaptureDelegate: NSObjectProtocol {
    func photoOutput(
        _ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: (any Error)?)
}
extension AVCapturePhotoCaptureDelegate {
    public func photoOutput(
        _ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: (any Error)?
    ) {}
}
public final class AVCapturePhotoOutput: NSObject, @unchecked Sendable {
    public func capturePhoto(with settings: AVCapturePhotoSettings, delegate: any AVCapturePhotoCaptureDelegate) {}
}
public final class AVCaptureVideoPreviewLayer: CALayer {
    public var videoGravity = AVLayerVideoGravity.resizeAspect
    public var session: AVCaptureSession?
    public init(session: AVCaptureSession) {
        self.session = session
        super.init()
    }
    public override init() { super.init() }
}

// MARK: Audio

public typealias AVAudioFrameCount = Int
public typealias AVAudioFramePosition = Int64

public func mach_absolute_time() -> UInt64 {
    DispatchTime.now().uptimeNanoseconds
}

public enum AVAudioCommonFormat: UInt, Sendable {
    case other = 0
    case pcmFormatFloat32 = 1
    case pcmFormatFloat64 = 2
    case pcmFormatInt16 = 3
    case pcmFormatInt32 = 4
}

public final class AVAudioFormat: NSObject, @unchecked Sendable {
    public var channelCount: UInt32
    public var sampleRate: Double
    public var commonFormat: AVAudioCommonFormat
    public var isInterleaved: Bool

    public override init() {
        channelCount = 0
        sampleRate = 0
        commonFormat = .pcmFormatFloat32
        isInterleaved = false
    }

    public init?(standardFormatWithSampleRate sampleRate: Double, channels: UInt32) {
        guard sampleRate > 0, channels > 0 else { return nil }
        channelCount = channels
        self.sampleRate = sampleRate
        commonFormat = .pcmFormatFloat32
        isInterleaved = false
    }

    public init?(commonFormat: AVAudioCommonFormat, sampleRate: Double, channels: UInt32, interleaved: Bool) {
        guard sampleRate > 0, channels > 0 else { return nil }
        channelCount = channels
        self.sampleRate = sampleRate
        self.commonFormat = commonFormat
        isInterleaved = interleaved
    }

    public static func == (a: AVAudioFormat, b: AVAudioFormat) -> Bool {
        a.channelCount == b.channelCount && a.sampleRate == b.sampleRate && a.commonFormat == b.commonFormat
    }
}

public final class AVAudioTime: NSObject, @unchecked Sendable {
    public var hostTime: UInt64
    public var isHostTimeValid: Bool
    public init(hostTime: UInt64) {
        self.hostTime = hostTime
        isHostTimeValid = true
    }
    public override init() {
        hostTime = 0
        isHostTimeValid = false
    }
    public static func seconds(forHostTime hostTime: UInt64) -> Double {
        Double(hostTime) / 1_000_000_000
    }
    public static func hostTime(forSeconds seconds: Double) -> UInt64 {
        UInt64(max(0, seconds) * 1_000_000_000)
    }
}

public enum AVAudioChannelData {
    case float(UnsafePointer<Float>)
    case int16(UnsafePointer<Int16>)
    case int32(UnsafePointer<Int32>)
}

open class AVAudioBuffer: NSObject, @unchecked Sendable {}

open class AVAudioPCMBuffer: AVAudioBuffer, @unchecked Sendable {
    public let format: AVAudioFormat
    public let frameCapacity: AVAudioFrameCount
    public var frameLength: AVAudioFrameCount
    public var stride: Int
    private var channelStorages: [UnsafeMutablePointer<Float>]
    private var channelPointers: UnsafeMutablePointer<UnsafeMutablePointer<Float>>

    public init?(pcmFormat format: AVAudioFormat, frameCapacity: AVAudioFrameCount) {
        guard format.channelCount > 0, frameCapacity > 0 else { return nil }
        self.format = format
        self.frameCapacity = frameCapacity
        self.frameLength = 0
        self.stride = 1
        let count = Int(format.channelCount)
        let capacity = max(1, Int(frameCapacity))
        var storages: [UnsafeMutablePointer<Float>] = []
        for _ in 0..<count {
            let pointer = UnsafeMutablePointer<Float>.allocate(capacity: capacity)
            pointer.initialize(repeating: 0, count: capacity)
            storages.append(pointer)
        }
        channelStorages = storages
        channelPointers = UnsafeMutablePointer<UnsafeMutablePointer<Float>>.allocate(capacity: count)
        for (index, pointer) in storages.enumerated() {
            channelPointers.advanced(by: index).initialize(to: pointer)
        }
        super.init()
    }

    public override init() {
        format = AVAudioFormat()
        frameCapacity = 0
        frameLength = 0
        stride = 1
        channelStorages = []
        channelPointers = UnsafeMutablePointer<UnsafeMutablePointer<Float>>.allocate(capacity: 1)
        super.init()
    }

    deinit {
        for pointer in channelStorages {
            pointer.deinitialize(count: max(1, Int(frameCapacity)))
            pointer.deallocate()
        }
        channelPointers.deallocate()
    }

    public var floatChannelData: UnsafePointer<UnsafeMutablePointer<Float>>? {
        format.channelCount > 0 ? UnsafePointer(channelPointers) : nil
    }

    private var emptyChannel = [Float](repeating: 0, count: 1)

    public func channelData(_ channel: Int) -> AVAudioChannelData {
        guard channel >= 0, channel < channelStorages.count else {
            return .float(emptyChannel.withUnsafeBufferPointer { $0.baseAddress! })
        }
        return .float(UnsafePointer(channelStorages[channel]))
    }
}

public final class AVReadOnlyAudioPCMBuffer: AVAudioBuffer, @unchecked Sendable {
    public let format: AVAudioFormat
    public let frameLength: AVAudioFrameCount
    public var stride: Int
    private var channels: [[Float]]

    public init(copying buffer: AVAudioPCMBuffer) {
        format = buffer.format
        frameLength = buffer.frameLength
        stride = buffer.stride
        let count = max(1, Int(buffer.format.channelCount))
        let samples = Int(buffer.frameLength) * max(1, buffer.stride)
        var copied: [[Float]] = []
        for channel in 0..<count {
            var values = [Float](repeating: 0, count: samples)
            if case .float(let data) = buffer.channelData(channel) {
                for i in 0..<samples { values[i] = data[i] }
            }
            copied.append(values)
        }
        channels = copied
        super.init()
    }

    public init(format: AVAudioFormat, frameLength: AVAudioFrameCount, channels: [[Float]]) {
        self.format = format
        self.frameLength = frameLength
        self.stride = 1
        self.channels = channels
        super.init()
    }

    public func channelData(_ channel: Int) -> AVAudioChannelData {
        guard channel >= 0, channel < channels.count else {
            let empty = UnsafeMutablePointer<Float>.allocate(capacity: 1)
            return .float(UnsafePointer(empty))
        }
        return channels[channel].withUnsafeBufferPointer { .float($0.baseAddress!) }
    }

    public var floatChannelData: UnsafePointer<UnsafeMutablePointer<Float>>? { nil }
}

public typealias AVAudioNodeTapBlock = @Sendable (AVAudioPCMBuffer, AVAudioTime) -> Void
public typealias AVAudioReadOnlyNodeTapBlock = @Sendable (AVReadOnlyAudioPCMBuffer, AVAudioTime) -> Void

open class AVAudioNode: NSObject, @unchecked Sendable {
    public weak var engine: AVAudioEngine?
    public func outputFormat(forBus bus: Int) -> AVAudioFormat {
        AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1) ?? AVAudioFormat()
    }
    public func installTap(
        onBus bus: Int, bufferSize: UInt32, format: AVAudioFormat?, block: @escaping AVAudioNodeTapBlock
    ) {}
    public func removeTap(onBus bus: Int) {}
    public func installAudioTap(
        onBus bus: Int, bufferSize: UInt32, format: AVAudioFormat?, block: @escaping AVAudioReadOnlyNodeTapBlock
    ) throws {}
}

public final class AVAudioInputNode: AVAudioNode, @unchecked Sendable {
    public override func outputFormat(forBus bus: Int) -> AVAudioFormat {
        AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1) ?? AVAudioFormat()
    }
}

public final class AVAudioMixerNode: AVAudioNode, @unchecked Sendable {}
public final class AVAudioOutputNode: AVAudioNode, @unchecked Sendable {}

public enum AVAudioPlayerNodeCompletionCallbackType: Int, Sendable {
    case dataConsumed = 0
    case dataRendered
    case dataPlayedBack
}

public final class AVAudioPlayerNode: AVAudioNode, @unchecked Sendable {
    private var completionHandler: (@Sendable (AVAudioPlayerNodeCompletionCallbackType) -> Void)?

    public func scheduleFile(
        _ file: AVAudioFile, at when: AVAudioTime?,
        completionCallbackType: AVAudioPlayerNodeCompletionCallbackType,
        completionHandler: (@Sendable (AVAudioPlayerNodeCompletionCallbackType) -> Void)? = nil
    ) {
        self.completionHandler = completionHandler
    }

    public func scheduleBuffer(
        _ buffer: AVAudioBuffer, at when: AVAudioTime? = nil,
        completionCallbackType: AVAudioPlayerNodeCompletionCallbackType,
        completionHandler: (@Sendable (AVAudioPlayerNodeCompletionCallbackType) -> Void)? = nil
    ) {
        self.completionHandler = completionHandler
    }

    public func scheduleBuffer(
        _ buffer: AVReadOnlyAudioPCMBuffer, completionCallbackType: AVAudioPlayerNodeCompletionCallbackType,
        completionHandler: (@Sendable () -> Void)? = nil
    ) {
        if let completionHandler {
            let wrapped: @Sendable (AVAudioPlayerNodeCompletionCallbackType) -> Void = { _ in completionHandler() }
            self.completionHandler = wrapped
        } else {
            self.completionHandler = nil
        }
    }

    public func playAudio() throws {}
    public func stop() {}
}

public final class AVAudioEngine: NSObject, @unchecked Sendable {
    public let inputNode = AVAudioInputNode()
    public let mainMixerNode = AVAudioMixerNode()
    public let outputNode = AVAudioOutputNode()
    public private(set) var isRunning = false

    public override init() {
        super.init()
        inputNode.engine = self
        mainMixerNode.engine = self
        outputNode.engine = self
    }

    public func attach(_ node: AVAudioNode) {
        node.engine = self
    }
    public func connectNode(_ node: AVAudioNode, to destination: AVAudioNode, format: AVAudioFormat?) throws {
        node.engine = self
    }
    public func start() throws { isRunning = true }
    public func stop() { isRunning = false }
    public func detach(_ node: AVAudioNode) { node.engine = nil }
}

public final class AVAudioFile: NSObject, @unchecked Sendable {
    public let url: URL
    public let processingFormat: AVAudioFormat
    public private(set) var length: AVAudioFramePosition
    private var samples: [Float]
    private var isOpen = true

    public init(forReading fileURL: URL) throws {
        let data = try Data(contentsOf: fileURL)
        guard data.count >= 20, data.prefix(4) == Data("OAVF".utf8) else { throw AVUnavailable() }
        let rate: Double = data.withUnsafeBytes { $0.load(fromByteOffset: 4, as: Double.self) }
        let channels: UInt32 = data.withUnsafeBytes { $0.load(fromByteOffset: 12, as: UInt32.self) }
        let frameCount: UInt64 = data.withUnsafeBytes { $0.load(fromByteOffset: 16, as: UInt64.self) }
        guard rate > 0, channels > 0, let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: channels)
        else { throw AVUnavailable() }
        url = fileURL
        processingFormat = format
        length = Int64(frameCount)
        let byteCount = data.count - 24
        let count = max(0, byteCount / MemoryLayout<Float>.size)
        var values = [Float](repeating: 0, count: count)
        data.withUnsafeBytes { buffer in
            values.withUnsafeMutableBytes { out in
                out.copyMemory(from: UnsafeRawBufferPointer(rebasing: buffer[24...]))
            }
        }
        samples = values
        super.init()
    }

    public init(forWriting fileURL: URL, settings: [String: Any]) throws {
        url = fileURL
        let rate = (settings[AVSampleRateKey] as? Double) ?? 44_100
        let channels = UInt32(settings[AVNumberOfChannelsKey] as? Int ?? 1)
        guard let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: max(1, channels)) else {
            throw AVUnavailable()
        }
        processingFormat = format
        length = 0
        samples = []
        super.init()
        try writeHeader(frameCount: 0)
    }

    private func writeHeader(frameCount: UInt64) throws {
        var data = Data("OAVF".utf8)
        var rate = processingFormat.sampleRate
        var channels = processingFormat.channelCount
        var count = frameCount
        withUnsafeBytes(of: &rate) { data.append(contentsOf: $0) }
        withUnsafeBytes(of: &channels) { data.append(contentsOf: $0) }
        withUnsafeBytes(of: &count) { data.append(contentsOf: $0) }
        try data.write(to: url, options: .atomic)
    }

    public func write(from buffer: AVAudioPCMBuffer) throws {
        guard isOpen else { throw AVUnavailable() }
        let count = Int(buffer.frameLength) * max(1, buffer.stride) * max(1, Int(buffer.format.channelCount))
        var added = [Float](repeating: 0, count: count)
        if case .float(let data) = buffer.channelData(0) {
            let sampleCount = Int(buffer.frameLength) * max(1, buffer.stride)
            for i in 0..<min(added.count, sampleCount) { added[i] = data[i] }
        }
        samples.append(contentsOf: added)
        length += Int64(buffer.frameLength)
        var data = Data("OAVF".utf8)
        var rate = processingFormat.sampleRate
        var channels = processingFormat.channelCount
        var frameCount = UInt64(length)
        withUnsafeBytes(of: &rate) { data.append(contentsOf: $0) }
        withUnsafeBytes(of: &channels) { data.append(contentsOf: $0) }
        withUnsafeBytes(of: &frameCount) { data.append(contentsOf: $0) }
        samples.withUnsafeBytes { data.append(contentsOf: $0) }
        try data.write(to: url, options: .atomic)
    }

    public func write(from buffer: AVReadOnlyAudioPCMBuffer) throws {
        guard isOpen else { throw AVUnavailable() }
        let sampleCount = Int(buffer.frameLength) * max(1, buffer.stride)
        var added = [Float](repeating: 0, count: sampleCount)
        if case .float(let data) = buffer.channelData(0) {
            for i in 0..<sampleCount { added[i] = data[i] }
        }
        samples.append(contentsOf: added)
        length += Int64(buffer.frameLength)
    }

    public func read(into buffer: AVAudioPCMBuffer, frameCount: AVAudioFrameCount) throws {
        let capacity = Int(buffer.frameCapacity)
        let count = min(capacity, Int(frameCount), max(0, Int(length)))
        if let data = buffer.floatChannelData?[0] {
            for i in 0..<count where i < samples.count { data[i] = samples[i] }
        }
        buffer.frameLength = AVAudioFrameCount(count)
    }

    public func close() { isOpen = false }
}

extension Notification.Name {
    public static let AVAudioEngineConfigurationChange = Notification.Name("AVAudioEngineConfigurationChange")
}

public protocol AVAudioPlayerDelegate: NSObjectProtocol {
    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool)
    func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: (any Error)?)
}
extension AVAudioPlayerDelegate {
    public func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {}
    public func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: (any Error)?) {}
}
public final class AVAudioPlayer: NSObject, @unchecked Sendable {
    public weak var delegate: (any AVAudioPlayerDelegate)?
    public var volume: Float = 1
    public var isPlaying: Bool { false }
    public init(data: Data) throws { throw AVUnavailable() }
    public func play() -> Bool { false }
    public func stop() {}
}
public final class AVAudioRecorder: NSObject, @unchecked Sendable {
    public let url: URL
    public var currentTime: TimeInterval { 0 }
    public init(url: URL, settings: [String: Any]) throws { throw AVUnavailable() }
    public func record() -> Bool { false }
    public func stop() {}
    @discardableResult public func deleteRecording() -> Bool { false }
}

public final class AVAudioSession: NSObject, @unchecked Sendable {
    public struct Category: Hashable, RawRepresentable, Sendable {
        public let rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
        public static let playback = Category(rawValue: "AVAudioSessionCategoryPlayback")
    }
    public struct Mode: Hashable, RawRepresentable, Sendable {
        public let rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
        public static let spokenAudio = Mode(rawValue: "AVAudioSessionModeSpokenAudio")
    }
    public struct CategoryOptions: OptionSet, Sendable {
        public let rawValue: UInt
        public init(rawValue: UInt) { self.rawValue = rawValue }
        public static let duckOthers = CategoryOptions(rawValue: 2)
    }
    public struct SetActiveOptions: OptionSet, Sendable {
        public let rawValue: UInt
        public init(rawValue: UInt) { self.rawValue = rawValue }
        public static let notifyOthersOnDeactivation = SetActiveOptions(rawValue: 1)
    }
    nonisolated(unsafe) static let shared = AVAudioSession()
    public class func sharedInstance() -> AVAudioSession { shared }
    public func setCategory(_ category: Category, mode: Mode, options: CategoryOptions = []) throws {}
    public func setActive(_ active: Bool, options: SetActiveOptions = []) throws {}
}

// MARK: Speech

public final class AVSpeechSynthesisVoice: NSObject, @unchecked Sendable {
    public enum Quality: Int, Sendable {
        case `default` = 1
        case enhanced, premium
    }
    public let identifier: String
    public let name: String
    public let language: String
    public let quality = Quality.default
    public init?(identifier: String) { nil }
    public init?(language: String?) { nil }
    public class func speechVoices() -> [AVSpeechSynthesisVoice] { [] }
    public class func currentLanguageCode() -> String {
        Locale.current.identifier.replacingOccurrences(of: "_", with: "-")
    }
}
public final class AVSpeechUtterance: NSObject, @unchecked Sendable {
    public var voice: AVSpeechSynthesisVoice?
    public var rate: Float = 0.5
    public var pitchMultiplier: Float = 1
    public var volume: Float = 1
    public let speechString: String
    public init(string: String) {
        speechString = string
        super.init()
    }
}
public enum AVSpeechBoundary: Int, Sendable {
    case immediate = 0
    case word
}
public protocol AVSpeechSynthesizerDelegate: NSObjectProtocol {
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance)
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance)
}
extension AVSpeechSynthesizerDelegate {
    public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {}
    public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {}
}
public final class AVSpeechSynthesizer: NSObject, @unchecked Sendable {
    public typealias BufferCallback = @Sendable (AVAudioBuffer?) -> Void
    public weak var delegate: (any AVSpeechSynthesizerDelegate)?
    public var isSpeaking: Bool { false }
    /// Nothing is spoken: the utterance is finished at once, so what waits for its end goes on.
    public func speak(_ utterance: AVSpeechUtterance) { delegate?.speechSynthesizer(self, didFinish: utterance) }
    @discardableResult public func stopSpeaking(at boundary: AVSpeechBoundary) -> Bool { false }
    public func write(_ utterance: AVSpeechUtterance, toBufferCallback block: @escaping BufferCallback) {
        block(nil)
    }
}
