import AVFoundation
import CoreVideo
import Foundation
import IOSurface
import Testing

/// A two second clip made with the system's ffmpeg: red for the first second, then blue; 64 x 32, 10 frames a second.
private func clip(_ extra: [String] = [], name: String = "clip.mp4") throws -> URL {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ooidget-media-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let file = folder.appendingPathComponent(name)
    let ffmpeg = Process()
    ffmpeg.executableURL = URL(fileURLWithPath: "/usr/bin/ffmpeg")
    ffmpeg.arguments =
        [
            "-nostdin", "-loglevel", "error", "-f", "lavfi", "-i", "color=red:s=64x32:r=10:d=1", "-f", "lavfi", "-i",
            "color=blue:s=64x32:r=10:d=1", "-filter_complex", "concat=n=2", "-pix_fmt", "yuv420p", "-g", "4",
        ] + extra + [file.path]
    try ffmpeg.run()
    ffmpeg.waitUntilExit()
    try #require(ffmpeg.terminationStatus == 0)
    return file
}

/// The middle pixel as (red, green, blue), from a picture's BGRA bytes.
private func middle(_ image: CGImage) -> (Int, Int, Int) {
    let pixel = image._straightPixel(x: image.width / 2, y: image.height / 2) ?? (0, 0, 0, 0)
    return (Int(pixel.0), Int(pixel.1), Int(pixel.2))
}

private func isRed(_ c: (Int, Int, Int)) -> Bool { c.0 > 200 && c.2 < 60 }
private func isBlue(_ c: (Int, Int, Int)) -> Bool { c.2 > 200 && c.0 < 60 }

@Suite(.enabled(if: FileManager.default.isExecutableFile(atPath: "/usr/bin/ffmpeg"))) struct MediaTests {
    @Test func aFilesLengthAndItsFrameAtATimeAreRead() async throws {
        let asset = AVURLAsset(url: try clip())
        let seconds = try await asset.load(.duration).seconds
        #expect(abs(seconds - 2) < 0.15)
        let generator = AVAssetImageGenerator(asset: asset)
        // (forwards, back, ahead past a key frame and past the end: each the frame showing then)
        for (time, red) in [
            (0.0, true), (0.5, true), (1.5, false), (0.95, true), (1.0, false), (0.1, true), (9, false),
        ] {
            let made = try await generator.image(at: CMTime(seconds: time, preferredTimescale: 600))
            #expect(made.image.width == 64 && made.image.height == 32)
            #expect(red ? isRed(middle(made.image)) : isBlue(middle(made.image)), "at \(time)")
            #expect(made.actualTime.seconds <= time + 0.001, "at \(time)")
        }
        generator.maximumSize = CGSize(width: 32, height: 32)
        let small = try await generator.image(at: .zero).image
        #expect(small.width == 32 && small.height == 16)
    }

    /// The first time asked of a file may be far into it, past more frames than are walked through one by one.
    @Test func theFirstFrameAskedForMayBeFarIn() async throws {
        let folder = try clip().deletingLastPathComponent()
        let long = folder.appendingPathComponent("long.mp4")
        let ffmpeg = Process()
        ffmpeg.executableURL = URL(fileURLWithPath: "/usr/bin/ffmpeg")
        ffmpeg.arguments = [
            "-nostdin", "-loglevel", "error", "-f", "lavfi", "-i", "color=red:s=32x32:r=30:d=200", "-f", "lavfi", "-i",
            "color=blue:s=32x32:r=30:d=100", "-filter_complex", "concat=n=2", "-pix_fmt", "yuv420p", "-g", "60",
            long.path,
        ]
        try ffmpeg.run()
        ffmpeg.waitUntilExit()
        try #require(ffmpeg.terminationStatus == 0)
        let made = try await AVAssetImageGenerator(asset: AVURLAsset(url: long)).image(
            at: CMTime(seconds: 250, preferredTimescale: 600))
        #expect(isBlue(middle(made.image)))
        #expect(abs(made.actualTime.seconds - 250) < 0.1)
    }

    /// A frame further from a key frame than is decoded to is refused, not answered with an earlier one; and a
    /// cancelled request ends.
    @Test func whatCannotBeReachedIsNotAnsweredWithAnotherFrame() async throws {
        let one = try clip(["-g", "100000", "-keyint_min", "100000", "-sc_threshold", "0"])
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: one))
        let made = try await generator.image(at: CMTime(seconds: 1.5, preferredTimescale: 600))
        #expect(isBlue(middle(made.image)) && abs(made.actualTime.seconds - 1.5) < 0.11)
        generator.cancelAllCGImageGeneration()
        #expect(isRed(middle(try await generator.image(at: .zero).image)), "the next request is not cancelled")
    }

    /// A video turned a quarter by its file is given upright.
    @Test func aTurnedVideoIsGivenUpright() async throws {
        let file = try clip()
        let turned = file.deletingLastPathComponent().appendingPathComponent("turned.mp4")
        let ffmpeg = Process()
        ffmpeg.executableURL = URL(fileURLWithPath: "/usr/bin/ffmpeg")
        ffmpeg.arguments = [
            "-nostdin", "-loglevel", "error", "-display_rotation", "90", "-i", file.path, "-c", "copy", turned.path,
        ]
        try ffmpeg.run()
        ffmpeg.waitUntilExit()
        try #require(ffmpeg.terminationStatus == 0)
        let image = try await AVAssetImageGenerator(asset: AVURLAsset(url: turned)).image(at: .zero).image
        #expect(image.width == 32 && image.height == 64)
        #expect(isRed(middle(image)))
    }

    /// A file may come from anyone: a playlist that names other files, and what is no video, are not opened.
    @Test func whatIsNotAPlainVideoIsNotOpened() async throws {
        let folder = try clip().deletingLastPathComponent()
        let playlist = folder.appendingPathComponent("list.mp4")
        try "#EXTM3U\n#EXTINF:2,\nfile:///etc/hostname\n#EXT-X-ENDLIST\n".write(
            to: playlist, atomically: true, encoding: .utf8)
        let concat = folder.appendingPathComponent("concat.mov")
        try "ffconcat version 1.0\nfile clip.mp4\n".write(to: concat, atomically: true, encoding: .utf8)
        for file in [playlist, concat, folder.appendingPathComponent("absent.mp4")] {
            await #expect(throws: (any Error).self) {
                try await AVURLAsset(url: file).load(.duration)
            }
        }
        await #expect(throws: (any Error).self) {
            try await AVURLAsset(url: URL(string: "https://example.invalid/a.mp4")!).load(.duration)
        }
    }

    /// The player follows the host's clock, and its output gives a frame for each new time.
    @MainActor @Test func aPlayerGivesItsFramesAsItPlays() async throws {
        let item = AVPlayerItem(url: try clip())
        let output = AVPlayerItemVideoOutput(pixelBufferAttributes: nil)
        item.add(output)
        let player = AVPlayer(playerItem: item)
        for _ in 0..<200 where item.status == .unknown { try await Task.sleep(for: .milliseconds(10)) }
        try #require(item.status == .readyToPlay)
        player.seek(to: CMTime(seconds: 1.5, preferredTimescale: 600))
        let at = player.currentTime()
        #expect(abs(at.seconds - 1.5) < 0.01)
        // (decoded off the main thread: ready at a later asking)
        for _ in 0..<200 where !output.hasNewPixelBuffer(forItemTime: at) {
            try await Task.sleep(for: .milliseconds(10))
        }
        let buffer = try #require(output.copyPixelBuffer(forItemTime: at, itemTimeForDisplay: nil))
        let surface = try #require(CVPixelBufferGetIOSurface(buffer)?.takeUnretainedValue())
        #expect(surface.width == 64 && surface.baseAddress.load(as: UInt8.self) > 200)  // (blue first: BGRA)
        try await Task.sleep(for: .milliseconds(50))
        #expect(!output.hasNewPixelBuffer(forItemTime: at), "the same frame is not new")
        player.rate = 2
        try await Task.sleep(for: .milliseconds(100))
        #expect(player.currentTime().seconds > 1.65)
        player.pause()
    }

    /// A seek is done when the frame there is ready, and a time asked about and then left is not offered later.
    @MainActor @Test func aSeekEndsWithItsFrameReady() async throws {
        let item = AVPlayerItem(url: try clip())
        let output = AVPlayerItemVideoOutput(pixelBufferAttributes: nil)
        item.add(output)
        let player = AVPlayer(playerItem: item)
        for _ in 0..<200 where item.status == .unknown { try await Task.sleep(for: .milliseconds(10)) }
        for (time, blue) in [(1.5, true), (0.2, false), (1.9, true), (0.0, false)] {
            // (a seek just before, overtaken at once by the next)
            player.seek(to: CMTime(seconds: blue ? 0.5 : 1.7, preferredTimescale: 600))
            await withCheckedContinuation { done in
                player.seek(
                    to: CMTime(seconds: time, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero
                ) { _ in done.resume() }
            }
            let at = player.currentTime()
            #expect(output.hasNewPixelBuffer(forItemTime: at), "at \(time)")
            let buffer = try #require(output.copyPixelBuffer(forItemTime: at, itemTimeForDisplay: nil))
            let surface = try #require(CVPixelBufferGetIOSurface(buffer)?.takeUnretainedValue())
            #expect((surface.baseAddress.load(as: UInt8.self) > 200) == blue, "at \(time)")
        }
    }

    @MainActor @Test func aFileThatIsNoVideoFails() async throws {
        let item = AVPlayerItem(url: URL(fileURLWithPath: "/etc/hostname"))
        for _ in 0..<200 where item.status == .unknown { try await Task.sleep(for: .milliseconds(10)) }
        #expect(item.status == .failed)
    }
}
