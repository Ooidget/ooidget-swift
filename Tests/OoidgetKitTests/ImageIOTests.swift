#if canImport(ImageIO)
    import Foundation
    import ImageIO
    import Testing

    @testable import OoidgetKit

    @Suite struct ImageIOTests {
        @Test func aPictureGoesThroughADestinationAndComesBackThroughASource() throws {
            try host.with { _, _ in
                let rgba = [UInt8]((0..<8).flatMap { _ in [200, 30, 30, 255] })
                let picture = try #require(CGImage(straightRGBA: rgba, width: 4, height: 2))
                let data = NSMutableData()
                let destination = try #require(CGImageDestinationCreateWithData(data, "public.png", 1, nil))
                CGImageDestinationAddImage(destination, picture, nil)
                #expect(CGImageDestinationFinalize(destination) && data.length > 8)
                let source = try #require(CGImageSourceCreateWithData(data, nil))
                #expect(CGImageSourceGetCount(source) == 1)
                let properties = try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any])
                #expect(properties[kCGImagePropertyPixelWidth as String] as? Int == 4)
                #expect(properties[kCGImagePropertyOrientation as String] == nil)
                let back = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
                #expect(back.width == 4 && back.height == 2)
                let options = [kCGImageSourceThumbnailMaxPixelSize: 2] as CFDictionary
                let small = try #require(CGImageSourceCreateThumbnailAtIndex(source, 0, options))
                #expect(small.width == 2 && small.height == 1)
                #expect(CGImageSourceCreateWithData(Data([1, 2, 3]) as CFData, nil) == nil)
            }
        }
    }
#endif

#if canImport(CryptoKit)
    import AVFoundation
    import CoreLocation
    import CryptoKit
    import IOSurface
    import MetalKit
    import ModelIO

    @Suite struct FrameworkShellTests {
        @Test func mediaTimeIsRealAndMediaItselfIsNotAvailable() async throws {
            let time = CMTime(seconds: 1.5, preferredTimescale: 600)
            #expect(time.value == 900 && time.seconds == 1.5 && time > .zero && CMTime.invalid.isValid == false)
            #expect((time + CMTime(value: 1, timescale: 2)).seconds == 2.0)
            #expect(throws: AVUnavailable.self) {
                try AVAssetWriter(outputURL: URL(fileURLWithPath: "/tmp/x.mov"), fileType: .mov)
            }
            #expect(throws: AVUnavailable.self) { try AVAudioPlayer(data: Data()) }
            let asset = AVURLAsset(url: URL(fileURLWithPath: "/tmp/none.mov"))
            await #expect(throws: AVUnavailable.self) { try await asset.load(.duration) }  // (no such file)
            #expect(AVCaptureDevice.default(for: .video) == nil && AVSpeechSynthesisVoice.speechVoices().isEmpty)
            // (whether a file can be played is found out off the main thread: OoidgetMediaTests)
            #expect(AVPlayerItem(url: URL(fileURLWithPath: "/tmp/none.mov")).status == .unknown)
            #expect(IOSurface(properties: [.width: 4]) == nil)
        }

        @Test func hashesAreCryptoKitsAndTheShellsSayTheyAreNotAvailable() throws {
            let hash = SHA256.hash(data: Data("abc".utf8)).map { String(format: "%02x", $0) }.joined()
            #expect(hash == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
            #expect(
                Insecure.MD5.hash(data: Data("abc".utf8)).map { String(format: "%02x", $0) }.joined()
                    == "900150983cd24fb0d6963f7d28e17f72")
            var running = SHA256()
            running.update(data: Data("a".utf8))
            running.update(data: Data("bc".utf8))
            #expect(running.finalize().map { String(format: "%02x", $0) }.joined() == hash)
            let long = String(repeating: "x", count: 1000)
            #expect(SHA256.hash(data: Data(long.utf8)).map { String(format: "%02x", $0) }.joined().count == 64)
            #expect(CLLocationManager.locationServicesEnabled() == false)
            #expect(MDLAsset.canImportFileExtension("usdz") == false)
            #expect(
                MDLAsset(url: nil, vertexDescriptor: nil, bufferAllocator: nil).childObjects(of: MDLMesh.self).isEmpty)
        }
    }
#endif
