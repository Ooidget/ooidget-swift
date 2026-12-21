// swift-format-ignore-file: AlwaysUseLowerCamelCase, TypeNamesShouldBeCapitalized

// The small part of AVKit that plays a picture: no video is shown here.
@_exported public import AVFoundation
public import SwiftUI

public struct VideoPlayer: View {
    public let player: AVPlayer?
    public init(player: AVPlayer?) { self.player = player }
    public var body: some View { EmptyView() }
}

public struct AVPlayerView: View {
    public var player: AVPlayer?
    public init(player: AVPlayer? = nil) { self.player = player }
    public var body: some View { EmptyView() }
}
