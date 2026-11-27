import Foundation
import AppKit
import ImageIO

public final class ImageStorageManager: @unchecked Sendable {
    public static let shared = ImageStorageManager()

    private let fileManager = FileManager.default
    private let baseDirectory: URL
    private let imagesDirectory: URL
    private let thumbnailsDirectory: URL

    public init(baseDirectory: URL? = nil) {
        let base: URL
        if let customBase = baseDirectory {
            base = customBase
        } else {
            let appSupport = FileManager.default.urls(
                for: .applicationSupportDirectory,
                in: .userDomainMask
            ).first!.appendingPathComponent("MemoryClip", isDirectory: true)
            base = appSupport.appendingPathComponent("blobs", isDirectory: true)
        }

        self.baseDirectory = base
        self.imagesDirectory = base.appendingPathComponent("images", isDirectory: true)
        self.thumbnailsDirectory = base.appendingPathComponent("thumbnails", isDirectory: true)

        try? fileManager.createDirectory(at: imagesDirectory, withIntermediateDirectories: true)
        try? fileManager.createDirectory(at: thumbnailsDirectory, withIntermediateDirectories: true)
    }

    /// Compresses and stores the main image and creates a 200x200 thumbnail
    public func saveImage(imageData: Data, hash: String) throws -> (binaryPath: String, thumbnailPath: String, byteSize: Int, dimensions: String) {
        guard let nsImage = NSImage(data: imageData),
              let tiffData = nsImage.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiffData) else {
            throw NSError(domain: "ImageStorageManager", code: 1, userInfo: [NSLocalizedDescriptionKey: "Invalid image data"])
        }

        let width = bitmap.pixelsWide
        let height = bitmap.pixelsHigh
        let dimensions = "\(width)×\(height)"

        // 1. Save compressed full image as JPEG (85% quality)
        let imageFilename = "\(hash).jpg"
        let fullImageURL = imagesDirectory.appendingPathComponent(imageFilename)
        guard let compressedData = bitmap.representation(using: NSBitmapImageRep.FileType.jpeg, properties: [NSBitmapImageRep.PropertyKey.compressionFactor: 0.85]) else {
            throw NSError(domain: "ImageStorageManager", code: 2, userInfo: [NSLocalizedDescriptionKey: "JPEG compression failed"])
        }
        try compressedData.write(to: fullImageURL, options: .atomic)

        // 2. Generate 200x200 thumbnail
        let thumbnailData = generateThumbnail(from: bitmap, maxDimension: 200) ?? compressedData
        let thumbFilename = "\(hash)_thumb.jpg"
        let thumbURL = thumbnailsDirectory.appendingPathComponent(thumbFilename)
        try thumbnailData.write(to: thumbURL, options: .atomic)

        let relativeBinary = "blobs/images/\(imageFilename)"
        let relativeThumb = "blobs/thumbnails/\(thumbFilename)"
        let totalBytes = compressedData.count + thumbnailData.count

        return (relativeBinary, relativeThumb, totalBytes, dimensions)
    }

    /// Resolves full URL from a relative path
    public func resolveURL(for relativePath: String) -> URL {
        let parent = baseDirectory.deletingLastPathComponent()
        return parent.appendingPathComponent(relativePath)
    }

    /// Loads NSImage from a relative path
    public func loadImage(at relativePath: String) -> NSImage? {
        let url = resolveURL(for: relativePath)
        guard fileManager.fileExists(atPath: url.path) else { return nil }
        return NSImage(contentsOf: url)
    }

    /// Deletes an image at relative path
    public func deleteImage(at relativePath: String) {
        let url = resolveURL(for: relativePath)
        try? fileManager.removeItem(at: url)
    }

    private func generateThumbnail(from bitmap: NSBitmapImageRep, maxDimension: CGFloat) -> Data? {
        let origWidth = CGFloat(bitmap.pixelsWide)
        let origHeight = CGFloat(bitmap.pixelsHigh)
        guard origWidth > 0 && origHeight > 0 else { return nil }

        let scale = min(maxDimension / origWidth, maxDimension / origHeight)
        let targetWidth = max(1, Int(origWidth * min(scale, 1.0)))
        let targetHeight = max(1, Int(origHeight * min(scale, 1.0)))

        guard let colorSpace = bitmap.colorSpace.cgColorSpace ?? CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                data: nil,
                width: targetWidth,
                height: targetHeight,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ),
              let cgImage = bitmap.cgImage else {
            return nil
        }

        context.interpolationQuality = CGInterpolationQuality.medium
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: targetWidth, height: targetHeight))

        guard let scaledCGImage = context.makeImage() else { return nil }
        let scaledBitmap = NSBitmapImageRep(cgImage: scaledCGImage)
        return scaledBitmap.representation(using: NSBitmapImageRep.FileType.jpeg, properties: [NSBitmapImageRep.PropertyKey.compressionFactor: 0.75])
    }
}
