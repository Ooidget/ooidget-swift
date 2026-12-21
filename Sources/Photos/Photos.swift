// swift-format-ignore-file: AlwaysUseLowerCamelCase, TypeNamesShouldBeCapitalized

// The small part of PhotoKit that the photo library browser names. There is no photo library here:
// every fetch is empty and every image request finds no picture.
@_exported public import AppKit
public import CoreGraphics
public import Foundation

public enum PHAuthorizationStatus: Int, Sendable {
    case notDetermined = 0
    case restricted = 1
    case denied = 2
    case authorized = 3
    case limited = 4
}

public enum PHAccessLevel: Int, Sendable {
    case addOnly = 1
    case readWrite = 2
}

public enum PHAssetMediaType: Int, Sendable {
    case unknown = 0
    case image = 1
    case video = 2
    case audio = 3
}

public enum PHAssetCollectionType: Int, Sendable {
    case album = 1
    case smartAlbum = 2
    case moment = 3
}

public enum PHAssetCollectionSubtype: Int, Sendable {
    case any = 0
    case albumRegular = 2
    case albumSynced = 4
    case albumCloudShared = 6
    case albumSyncedFaces = 16
    case smartAlbumGeneric = 201
    case smartAlbumPanoramas = 202
    case smartAlbumVideos = 203
    case smartAlbumFavorites = 204
    case smartAlbumTimelapses = 205
    case smartAlbumAllHidden = 206
    case smartAlbumRecentlyAdded = 207
    case smartAlbumBursts = 208
    case smartAlbumSlomoVideos = 209
    case smartAlbumUserLibrary = 210
    case smartAlbumScreenshots = 211
}

public enum PHCollectionListType: Int, Sendable {
    case momentList = 1
    case folder = 2
    case smartFolder = 3
}

public enum PHCollectionListSubtype: Int, Sendable {
    case any = 0
    case smartFolderFaces = 1
    case smartFolderEvents = 2
    case smartFolderPlaces = 3
    case smartFolderRegular = 4
}

public enum PHImageContentMode: Int, Sendable {
    case aspectFit = 0
    case aspectFill = 1
}

public enum PHImageRequestOptionsDeliveryMode: Int, Sendable {
    case opportunistic = 0
    case highQualityFormat = 1
    case fastFormat = 2
}

public enum PHImageRequestOptionsResizeMode: Int, Sendable {
    case none = 0
    case fast = 1
    case exact = 2
}

public typealias PHImageRequestID = Int32
public let PHImageResultIsDegradedKey = "PHImageResultIsDegradedKey"
public let PHImageCancelledKey = "PHImageCancelledKey"
public let PHImageErrorKey = "PHImageErrorKey"

open class PHObject: NSObject {
    public var localIdentifier: String = ""
    public override init() { super.init() }
}

open class PHCollection: PHObject {
    public var localizedTitle: String?
    public class func fetchCollections(
        in collectionList: PHCollectionList, options: PHFetchOptions?
    ) -> PHFetchResult<PHCollection> { PHFetchResult() }
}

public final class PHAssetCollection: PHCollection {
    public var assetCollectionSubtype = PHAssetCollectionSubtype.albumRegular
    public var estimatedAssetCount = 0
    public class func fetchAssetCollections(
        with type: PHAssetCollectionType, subtype: PHAssetCollectionSubtype, options: PHFetchOptions?
    ) -> PHFetchResult<PHAssetCollection> { PHFetchResult() }
}

public final class PHCollectionList: PHCollection {
    public class func fetchTopLevelUserCollections(with options: PHFetchOptions?) -> PHFetchResult<PHCollection> {
        PHFetchResult()
    }
    public class func fetchCollectionLists(
        with type: PHCollectionListType, subtype: PHCollectionListSubtype, options: PHFetchOptions?
    ) -> PHFetchResult<PHCollectionList> { PHFetchResult() }
}

public final class PHAsset: PHObject {
    public var creationDate: Date?
    public var addedDate: Date?
    public var mediaType = PHAssetMediaType.unknown
    public var pixelWidth = 0
    public var pixelHeight = 0
    public var duration: TimeInterval = 0
    public var isHidden = false
    public var isFavorite = false

    public class func fetchAssets(
        with mediaType: PHAssetMediaType, options: PHFetchOptions?
    ) -> PHFetchResult<PHAsset> { PHFetchResult() }
    public class func fetchAssets(
        in collection: PHAssetCollection?, options: PHFetchOptions?
    ) -> PHFetchResult<PHAsset> { PHFetchResult() }
    public class func fetchAssets(
        withLocalIdentifiers identifiers: [String], options: PHFetchOptions?
    ) -> PHFetchResult<PHAsset> { PHFetchResult() }
    public class func fetchKeyAssets(
        in collection: PHAssetCollection, options: PHFetchOptions?
    ) -> PHFetchResult<PHAsset>? { nil }
}

public final class PHFetchOptions: NSObject {
    public var predicate: NSPredicate?
    public var sortDescriptors: [NSSortDescriptor]?
    public var fetchLimit = 0
    public var includeHiddenAssets = false
    public var includeAllBurstAssets = false
    public override init() { super.init() }
}

public final class PHFetchResult<Object: AnyObject>: NSObject {
    private let items: [Object]
    public init(items: [Object] = []) {
        self.items = items
        super.init()
    }
    public var count: Int { items.count }
    public func object(at index: Int) -> Object { items[index] }
    public var firstObject: Object? { items.first }
    public var lastObject: Object? { items.last }
    public func contains(_ object: Object) -> Bool { items.contains { $0 === object } }
}

public final class PHChange: NSObject {
    public override init() { super.init() }
}

public protocol PHPhotoLibraryChangeObserver: AnyObject {
    func photoLibraryDidChange(_ changeInstance: PHChange)
}

public final class PHPhotoLibrary: NSObject, @unchecked Sendable {
    nonisolated(unsafe) private static let instance = PHPhotoLibrary()
    public class func shared() -> PHPhotoLibrary { instance }
    public func register(_ observer: any PHPhotoLibraryChangeObserver) {}
    public func unregisterChangeObserver(_ observer: any PHPhotoLibraryChangeObserver) {}
    public static func authorizationStatus(for accessLevel: PHAccessLevel) -> PHAuthorizationStatus { .denied }
    public static func requestAuthorization(for accessLevel: PHAccessLevel) async -> PHAuthorizationStatus { .denied }
}

public final class PHImageRequestOptions: NSObject {
    public var isNetworkAccessAllowed = false
    public var deliveryMode = PHImageRequestOptionsDeliveryMode.highQualityFormat
    public var resizeMode = PHImageRequestOptionsResizeMode.none
    public var isSynchronous = false
    public override init() { super.init() }
}

public final class PHImageManager: NSObject, @unchecked Sendable {
    public static func `default`() -> PHImageManager { shared }
    private static let shared = PHImageManager()
    @discardableResult public func requestImage(
        for asset: PHAsset, targetSize: CGSize, contentMode: PHImageContentMode, options: PHImageRequestOptions?,
        resultHandler: @escaping @Sendable (NSImage?, [AnyHashable: Any]?) -> Void
    ) -> PHImageRequestID {
        resultHandler(nil, nil)
        return 0
    }
    public func cancelImageRequest(_ requestID: PHImageRequestID) {}
}
