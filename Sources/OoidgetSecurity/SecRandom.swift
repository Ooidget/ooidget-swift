// swift-format-ignore-file: AlwaysUseLowerCamelCase

public import Foundation

public struct SecRandomRef: Sendable {}
public let kSecRandomDefault: SecRandomRef? = nil

/// Random bytes from the system's source of them.
public func SecRandomCopyBytes(_ rnd: SecRandomRef?, _ count: Int, _ bytes: UnsafeMutableRawPointer) -> Int32 {
    var generator = SystemRandomNumberGenerator()
    let pointer = bytes.assumingMemoryBound(to: UInt8.self)
    for index in 0..<count { pointer[index] = UInt8.random(in: 0...255, using: &generator) }
    return 0
}
