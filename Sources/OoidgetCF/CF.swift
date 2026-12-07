// swift-format-ignore-file: AlwaysUseLowerCamelCase

// What an app writes of Core Foundation's types, as the Foundation types they bridge to there: `x as CFData` is Data
// made an NSData, and so on. Apple's Core Foundation C types are not those off Apple's systems; these stand in for them.
@_exported public import Foundation

public typealias OSStatus = Int32
public typealias CFData = NSData
public typealias CFMutableData = NSMutableData
public typealias CFURL = NSURL
public typealias CFDictionary = [AnyHashable: Any]
public typealias CFMutableDictionary = NSMutableDictionary
public typealias CFArray = [Any]
public typealias CFString = String
public typealias CFTypeRef = AnyObject
public typealias CFTimeInterval = Double
public typealias CFAbsoluteTime = Double

@inline(__always) public func CFAbsoluteTimeGetCurrent() -> CFAbsoluteTime { Date().timeIntervalSinceReferenceDate }
