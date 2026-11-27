import Foundation
import Vision
import AppKit

public final class OCRService: Sendable {
    public static let shared = OCRService()

    public init() {}

    /// Performs on-demand local Vision OCR text recognition from an image
    public func extractText(from imageURL: URL) async throws -> String {
        guard let image = NSImage(contentsOf: imageURL),
              let tiffData = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiffData),
              let cgImage = bitmap.cgImage else {
            throw NSError(domain: "OCRService", code: 1, userInfo: [NSLocalizedDescriptionKey: "Unable to extract image bitmap for OCR"])
        }

        return try await withCheckedThrowingContinuation { continuation in
            let request = VNRecognizeTextRequest { request, error in
                if let error = error {
                    continuation.resume(throwing: error)
                    return
                }

                guard let observations = request.results as? [VNRecognizedTextObservation] else {
                    continuation.resume(returning: "")
                    return
                }

                let recognized = observations.compactMap {
                    $0.topCandidates(1).first?.string
                }

                continuation.resume(returning: recognized.joined(separator: "\n"))
            }

            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true

            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do {
                try handler.perform([request])
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }
}
