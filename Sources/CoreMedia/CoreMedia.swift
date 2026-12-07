// swift-format-ignore-file: AlwaysUseLowerCamelCase

@_exported public import CoreVideo
// Core Media's time and sample buffers. Times are real; buffers are never made here (nothing reads or writes media).
public import Foundation

public typealias CMTimeValue = Int64
public typealias CMTimeScale = Int32

public struct CMTime: Equatable, Hashable, Comparable, Sendable {
    public var value: CMTimeValue
    public var timescale: CMTimeScale
    public var flags: UInt32 = 1
    public var epoch: Int64 = 0

    public init(value: CMTimeValue, timescale: CMTimeScale) {
        self.value = value
        self.timescale = timescale
    }
    public init(seconds: Double, preferredTimescale: CMTimeScale) {
        guard seconds.isFinite, preferredTimescale > 0 else {
            self = seconds == .infinity ? .positiveInfinity : .invalid
            return
        }
        let scaled = (seconds * Double(preferredTimescale)).rounded()
        self.init(
            value: scaled >= 9.2e18 ? .max : scaled <= -9.2e18 ? .min : Int64(scaled), timescale: preferredTimescale)
    }
    public static let zero = CMTime(value: 0, timescale: 1)
    public static var invalid: CMTime {
        var time = CMTime(value: 0, timescale: 0)
        time.flags = 0
        return time
    }
    public static var positiveInfinity: CMTime {
        var time = CMTime(value: 0, timescale: 0)
        time.flags = 5
        return time
    }
    public var isValid: Bool { flags & 1 != 0 }
    public var isNumeric: Bool { isValid && flags & 12 == 0 }
    public var isIndefinite: Bool { false }
    public var seconds: Double {
        if flags & 4 != 0 { return .infinity }
        guard isValid, timescale != 0 else { return .nan }
        return Double(value) / Double(timescale)
    }
    public static func < (a: CMTime, b: CMTime) -> Bool { a.seconds < b.seconds }
    public static func == (a: CMTime, b: CMTime) -> Bool {
        a.flags == b.flags && (a.timescale == b.timescale ? a.value == b.value : a.seconds == b.seconds)
    }
    public func hash(into hasher: inout Hasher) { hasher.combine(seconds) }
    public static func + (a: CMTime, b: CMTime) -> CMTime {
        CMTime(seconds: a.seconds + b.seconds, preferredTimescale: max(a.timescale, b.timescale, 1))
    }
    public static func - (a: CMTime, b: CMTime) -> CMTime {
        CMTime(seconds: a.seconds - b.seconds, preferredTimescale: max(a.timescale, b.timescale, 1))
    }
}

public func CMTimeGetSeconds(_ time: CMTime) -> Double { time.seconds }
public func CMTimeMake(value: Int64, timescale: Int32) -> CMTime { CMTime(value: value, timescale: timescale) }
public func CMTimeMakeWithSeconds(_ seconds: Double, preferredTimescale: Int32) -> CMTime {
    CMTime(seconds: seconds, preferredTimescale: preferredTimescale)
}

public final class CMSampleBuffer: @unchecked Sendable {
    public let imageBuffer: CVImageBuffer?
    public let presentationTimeStamp: CMTime
    init(imageBuffer: CVImageBuffer?, presentationTimeStamp: CMTime) {
        self.imageBuffer = imageBuffer
        self.presentationTimeStamp = presentationTimeStamp
    }
}
public func CMSampleBufferGetImageBuffer(_ buffer: CMSampleBuffer) -> CVImageBuffer? { buffer.imageBuffer }
public func CMSampleBufferGetPresentationTimeStamp(_ buffer: CMSampleBuffer) -> CMTime { buffer.presentationTimeStamp }
