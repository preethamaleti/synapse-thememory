import Foundation
import AppKit

public protocol ClipboardMonitorDelegate: AnyObject, Sendable {
    func clipboardMonitorDidCapture(item: ClipboardItem)
}

public final class ClipboardMonitor: @unchecked Sendable {
    private let repository: ClipboardRepository
    private let processor: ClipboardProcessor
    private var lastChangeCount: Int
    private var timer: Timer?
    private var isMonitoring: Bool = false
    private let lock = NSLock()

    public weak var delegate: ClipboardMonitorDelegate?

    public init(
        repository: ClipboardRepository,
        processor: ClipboardProcessor = .shared
    ) {
        self.repository = repository
        self.processor = processor
        self.lastChangeCount = NSPasteboard.general.changeCount
    }

    public func startMonitoring(interval: TimeInterval = 1.0) {
        lock.lock()
        defer { lock.unlock() }

        guard !isMonitoring else { return }
        isMonitoring = true
        lastChangeCount = NSPasteboard.general.changeCount

        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
                self?.checkPasteboard()
            }
            RunLoop.main.add(self.timer!, forMode: .common)
        }

        // Suspend monitoring when Mac goes to sleep and resume on wake
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(handleSleep),
            name: NSWorkspace.willSleepNotification,
            object: nil
        )
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(handleWake),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )
    }

    public func stopMonitoring() {
        lock.lock()
        defer { lock.unlock() }

        isMonitoring = false
        timer?.invalidate()
        timer = nil

        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }

    @objc private func handleSleep() {
        timer?.fireDate = Date.distantFuture
    }

    @objc private func handleWake() {
        lastChangeCount = NSPasteboard.general.changeCount
        timer?.fireDate = Date()
    }

    public func recordPaste() {
        lock.lock()
        defer { lock.unlock() }
        lastChangeCount = NSPasteboard.general.changeCount
    }

    public func checkPasteboard() {
        let currentCount = NSPasteboard.general.changeCount
        guard currentCount != lastChangeCount else {
            return
        }
        lastChangeCount = currentCount

        // Identify frontmost app
        var appName: String? = nil
        var bundleId: String? = nil
        if let frontmost = NSWorkspace.shared.frontmostApplication {
            appName = frontmost.localizedName
            bundleId = frontmost.bundleIdentifier
        }

        // Check if application is excluded from clipboard capture (e.g. Password Managers)
        if let bid = bundleId, repository.isAppExcluded(bundleId: bid) {
            return
        }

        // 1. Read clipboard image content
        var capturedImageData: Data? = nil
        let fileURLs = getCopiedFileURLs()

        if !fileURLs.isEmpty {
            // A. Copied File from Finder / File Manager
            let imageExtensions = Set(["png", "jpg", "jpeg", "webp", "gif", "heic", "tiff", "tif", "bmp", "ico", "icns", "avif"])
            if let firstURL = fileURLs.first {
                let ext = firstURL.pathExtension.lowercased()
                if imageExtensions.contains(ext),
                   FileManager.default.fileExists(atPath: firstURL.path),
                   let fileData = try? Data(contentsOf: firstURL), !fileData.isEmpty,
                   let _ = NSImage(data: fileData) {
                    // Read the ACTUAL image file contents from disk (never Finder's generic icon)
                    capturedImageData = fileData
                }
            }
        } else {
            // B. In-memory bitmap image (e.g. Screenshot ⌘⇧4, Browser "Copy Image", Figma, Preview)
            if let pngData = NSPasteboard.general.data(forType: .png), !pngData.isEmpty {
                capturedImageData = pngData
            } else if let tiffData = NSPasteboard.general.data(forType: .tiff), !tiffData.isEmpty {
                capturedImageData = tiffData
            } else if let images = NSPasteboard.general.readObjects(forClasses: [NSImage.self], options: nil) as? [NSImage],
                      let first = images.first,
                      let tiff = first.tiffRepresentation {
                capturedImageData = tiff
            }
        }

        // If image content is detected, save as an image item and return immediately
        if let imgData = capturedImageData, !imgData.isEmpty {
            let hash = processor.sha256(data: imgData)
            do {
                let (binPath, thumbPath, bytes, dimensions) = try ImageStorageManager.shared.saveImage(imageData: imgData, hash: hash)
                let item = ClipboardItem(
                    contentHash: hash,
                    contentType: .image,
                    contentSubtype: dimensions,
                    textContent: nil,
                    binaryPath: binPath,
                    thumbnailPath: thumbPath,
                    applicationName: appName,
                    applicationBundleId: bundleId,
                    sourceUrl: nil,
                    createdAt: Date(),
                    lastCopiedAt: Date(),
                    copyCount: 1,
                    isFavorite: false,
                    isPinned: false,
                    isSensitive: false,
                    byteSize: bytes
                )
                let savedItem = try repository.insertOrUpdate(item: item)
                delegate?.clipboardMonitorDidCapture(item: savedItem)
            } catch {
                #if DEBUG
                print("[MemoryClip] Error saving image clipboard item: \(error)")
                #endif
            }
            return
        }

        // 2. Read clipboard text content (only when no image is present)
        var capturedText: String? = NSPasteboard.general.string(forType: .string)
        if capturedText == nil || capturedText?.isEmpty == true {
            if let objects = NSPasteboard.general.readObjects(forClasses: [NSString.self], options: nil) as? [String],
               let first = objects.first, !first.isEmpty {
                capturedText = first
            }
        }
        if capturedText == nil || capturedText?.isEmpty == true {
            if let url = NSPasteboard.general.string(forType: .URL) ?? NSPasteboard.general.string(forType: .fileURL) {
                capturedText = url
            }
        }

        if let text = capturedText,
           !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            // Process text item
            let rawItem = processor.processText(
                text,
                applicationName: appName,
                applicationBundleId: bundleId
            )

            do {
                let savedItem = try repository.insertOrUpdate(item: rawItem)
                delegate?.clipboardMonitorDidCapture(item: savedItem)
            } catch {
                #if DEBUG
                print("[MemoryClip] Error saving clipboard item: \(error)")
                #endif
            }
            return
        }
    }

    private func getCopiedFileURLs() -> [URL] {
        // 1. Read objects for NSURL
        if let urls = NSPasteboard.general.readObjects(
            forClasses: [NSURL.self],
            options: [NSPasteboard.ReadingOptionKey.urlReadingFileURLsOnly: true]
        ) as? [URL], !urls.isEmpty {
            return urls
        }

        // 2. string forType: .fileURL
        if let fileURLString = NSPasteboard.general.string(forType: .fileURL),
           let url = URL(string: fileURLString), url.isFileURL {
            return [url]
        }

        // 3. Property list for NSFilenamesPboardType
        if let filenames = NSPasteboard.general.propertyList(forType: NSPasteboard.PasteboardType("NSFilenamesPboardType")) as? [String] {
            return filenames.map { URL(fileURLWithPath: $0) }
        }

        return []
    }
}
