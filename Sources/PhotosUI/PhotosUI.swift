// swift-format-ignore-file: AlwaysUseLowerCamelCase, TypeNamesShouldBeCapitalized

// The small part of PhotosUI that the photo picker uses. There is no photo library here: the picker
// closes at once with no selection, which a caller answers as any other empty pick.
@_exported public import UIKit

public protocol PHPickerViewControllerDelegate: AnyObject {
    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult])
}

public final class PHPickerResult: NSObject {
    public let itemProvider: NSItemProvider
    public init(itemProvider: NSItemProvider) {
        self.itemProvider = itemProvider
        super.init()
    }
}

public struct PHPickerFilter: Equatable, Sendable {
    public let identifier: String
    public static let images = PHPickerFilter(identifier: "images")
    public static let videos = PHPickerFilter(identifier: "videos")
    public static let livePhotos = PHPickerFilter(identifier: "livePhotos")
}

public struct PHPickerConfiguration {
    public enum Selection: Int {
        case `default` = 0
        case ordered = 1
    }
    public var filter: PHPickerFilter?
    public var selectionLimit = 1
    public var selection = Selection.default
    public init() {}
}

@MainActor public final class PHPickerViewController: UIViewController {
    public weak var delegate: (any PHPickerViewControllerDelegate)?
    public let configuration: PHPickerConfiguration
    public init(configuration: PHPickerConfiguration) {
        self.configuration = configuration
        super.init()
    }
}
