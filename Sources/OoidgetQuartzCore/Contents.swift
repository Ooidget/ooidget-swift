public import Foundation
public import IOSurface

extension CALayer {
    /// The layer's `contents` drawn in its bounds as `contentsGravity`, `contentsRect` and `contentsScale` say: a
    /// `CGImage`, or the pixels of an `IOSurface` (32-bit BGRA, premultiplied, as a GPU draws them). Upright on screen
    /// whatever the flips, as Core Animation's contents are (`isGeometryFlipped` does not turn them over).
    package func _drawContents(in ctx: CGContext) {
        guard var image = _contentsImage() else { return }
        let unit = CGRect(x: 0, y: 0, width: 1, height: 1)
        if contentsRect != unit {
            // (the unit rect's y goes down the picture's rows: Core Animation's on a flipped layer, and what an app
            //  that crops a strip asks for)
            let w = Double(image.width)
            let h = Double(image.height)
            let part = contentsRect.intersection(unit)
            guard !part.isNull, part.width > 0, part.height > 0,
                let cropped = image.cropping(
                    to: CGRect(x: part.minX * w, y: part.minY * h, width: part.width * w, height: part.height * h))
            else { return }
            image = cropped
        }
        let box = bounds
        guard box.width > 0, box.height > 0 else { return }
        let scale = contentsScale > 0 ? Double(contentsScale) : 1
        let natural = CGSize(width: Double(image.width) / scale, height: Double(image.height) / scale)
        // (the side that is the top on screen: the smaller y where this space goes down the screen)
        let down = ctx._yGoesDown
        var rect = box
        switch contentsGravity {
        case .resize: break
        case .resizeAspect, .resizeAspectFill:
            let kx = Double(box.width) / max(Double(natural.width), 1e-9)
            let ky = Double(box.height) / max(Double(natural.height), 1e-9)
            let k = contentsGravity == .resizeAspect ? min(kx, ky) : max(kx, ky)
            let size = CGSize(width: Double(natural.width) * k, height: Double(natural.height) * k)
            rect = CGRect(
                x: box.midX - size.width / 2, y: box.midY - size.height / 2, width: size.width, height: size.height)
        default:
            let name = contentsGravity.rawValue.lowercased()
            let x =
                name.hasSuffix("left")
                ? box.minX
                : name.hasSuffix("right")
                    ? box.maxX - natural.width
                    : box.midX - natural.width / 2
            let atTop = name.hasPrefix("top")
            let atBottom = name.hasPrefix("bottom")
            let y: CGFloat
            if atTop || atBottom {
                y = (atTop == down) ? box.minY : box.maxY - natural.height
            } else {
                y = box.midY - natural.height / 2
            }
            rect = CGRect(origin: CGPoint(x: x, y: y), size: natural)
        }
        ctx.saveGState()
        if down {
            // (Core Graphics draws a picture upright where y goes up: here it would be upside down)
            ctx.translateBy(x: 0, y: rect.minY + rect.maxY)
            ctx.scaleBy(x: 1, y: -1)
        }
        ctx.draw(image, in: rect)
        ctx.restoreGState()
    }

    /// The contents as a picture: nil for none, or for something this does not draw.
    private func _contentsImage() -> CGImage? {
        switch contents {
        case let image as CGImage: return image
        case let surface as IOSurface: return image(of: surface)
        default: return nil
        }
    }

    /// The surface's pixels now, copied once for each change (`seed`), under a name the window lets go of when it is
    /// no longer shown (`_CGPictures`' live pictures).
    private func image(of surface: IOSurface) -> CGImage? {
        if let kept = _surfaceImage, kept.id == surface._id, kept.seed == surface.seed { return kept.image }
        guard surface.bytesPerElement == 4 else { return nil }
        let bytes = [UInt8](UnsafeRawBufferPointer(start: surface.baseAddress, count: surface.allocationSize))
        let info = CGBitmapInfo(
            rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
        let image = CGImage(
            width: surface.width, height: surface.height, bytesPerRow: surface.bytesPerRow, bitmapInfo: info,
            colorSpace: nil, pixels: bytes)
        image._kept = _CGPictures.liveName(surface._id, surface.seed)
        _surfaceImage = (surface._id, surface.seed, image)
        return image
    }
}
