// swift-format-ignore-file: AlwaysUseLowerCamelCase

// AVFoundation with no media framework behind it: files cannot be decoded or written, no camera or microphone is found,
// nothing is spoken or played. Every call that would start something says it could not (a nil, a thrown error, false),
// which is what the app shows as "not available". The types are the ones the app names, with the members it uses.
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
    public init(url: URL, options: [String: Any]? = nil) {
        self.url = url
        super.init()
    }
}
public final class AVAssetTrack: NSObject, @unchecked Sendable {}

public final class AVAssetImageGenerator: NSObject, @unchecked Sendable {
    public var appliesPreferredTrackTransform = false
    public var requestedTimeToleranceBefore = CMTime.positiveInfinity
    public var requestedTimeToleranceAfter = CMTime.positiveInfinity
    public var maximumSize = CGSize.zero
    public init(asset: AVAsset) { super.init() }
    public func image(at requestedTime: CMTime) async throws -> (image: CGImage, actualTime: CMTime) {
        throw AVUnavailable()
    }
    public func cancelAllCGImageGeneration() {}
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
}

// MARK: Playback

public final class AVPlayerItemVideoOutput: NSObject, @unchecked Sendable {
    public init(pixelBufferAttributes: [String: Any]?) { super.init() }
    public func itemTime(forHostTime hostTimeInSeconds: CFTimeInterval) -> CMTime { .zero }
    public func hasNewPixelBuffer(forItemTime itemTime: CMTime) -> Bool { false }
    public func copyPixelBuffer(forItemTime itemTime: CMTime, itemTimeForDisplay: UnsafeMutablePointer<CMTime>?)
        -> CVPixelBuffer?
    { nil }
}
public final class AVPlayerItem: NSObject, @unchecked Sendable {
    public enum Status: Int, Sendable {
        case unknown = 0
        case readyToPlay, failed
    }
    public private(set) var status = Status.failed
    public var duration: CMTime { .invalid }
    public var canPlayReverse: Bool { false }
    public init(url: URL) { super.init() }
    public func add(_ output: AVPlayerItemVideoOutput) {}
}
public final class AVPlayer: NSObject, @unchecked Sendable {
    public enum ActionAtItemEnd: Int, Sendable {
        case advance = 0
        case pause, none
    }
    public var actionAtItemEnd = ActionAtItemEnd.pause
    public var automaticallyWaitsToMinimizeStalling = true
    public var isMuted = false
    public var volume: Float = 1
    public var rate: Float = 0
    public init(playerItem: AVPlayerItem?) { super.init() }
    public func currentTime() -> CMTime { .zero }
    public func play() {}
    public func replaceCurrentItem(with item: AVPlayerItem?) {}
    public func pause() {}
    public func seek(
        to time: CMTime, toleranceBefore: CMTime, toleranceAfter: CMTime,
        completionHandler: @escaping @Sendable (Bool) -> Void
    ) { completionHandler(false) }
    public func seek(to time: CMTime) {}
}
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

public final class AVAudioFormat: NSObject, @unchecked Sendable {
    public var channelCount: UInt32 { 0 }
    public var sampleRate: Double { 0 }
}
public final class AVAudioTime: NSObject, @unchecked Sendable {}
public final class AVAudioPCMBuffer: NSObject, @unchecked Sendable {
    public var frameLength: UInt32 { 0 }
    public var floatChannelData: UnsafePointer<UnsafeMutablePointer<Float>>? { nil }
}
public typealias AVAudioNodeTapBlock = @Sendable (AVAudioPCMBuffer, AVAudioTime) -> Void
public final class AVAudioInputNode: NSObject, @unchecked Sendable {
    public func outputFormat(forBus bus: Int) -> AVAudioFormat { AVAudioFormat() }
    public func installTap(
        onBus bus: Int, bufferSize: UInt32, format: AVAudioFormat?, block: @escaping AVAudioNodeTapBlock
    ) {}
    public func removeTap(onBus bus: Int) {}
}
public final class AVAudioEngine: NSObject, @unchecked Sendable {
    public let inputNode = AVAudioInputNode()
    public func start() throws { throw AVUnavailable() }
    public func stop() {}
}
public final class AVAudioFile: NSObject, @unchecked Sendable {
    public init(forReading fileURL: URL) throws { throw AVUnavailable() }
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
    public weak var delegate: (any AVSpeechSynthesizerDelegate)?
    public var isSpeaking: Bool { false }
    /// Nothing is spoken: the utterance is finished at once, so what waits for its end goes on.
    public func speak(_ utterance: AVSpeechUtterance) { delegate?.speechSynthesizer(self, didFinish: utterance) }
    @discardableResult public func stopSpeaking(at boundary: AVSpeechBoundary) -> Bool { false }
}
