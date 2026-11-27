import SwiftUI
import MemoryClipCore

public struct ClipboardItemRow: View {
    public let item: ClipboardItem
    public let isSelected: Bool
    public let quickIndex: Int?
    public let onSelect: () -> Void
    public let onPin: () -> Void
    public let onFavorite: () -> Void
    public let onDelete: () -> Void
    public let onAssignCollection: (() -> Void)?
    public let onOCR: (() -> Void)?
    public let onSmartActions: (() -> Void)?

    @State private var isHovered: Bool = false

    public init(
        item: ClipboardItem,
        isSelected: Bool,
        quickIndex: Int? = nil,
        onSelect: @escaping () -> Void,
        onPin: @escaping () -> Void,
        onFavorite: @escaping () -> Void,
        onDelete: @escaping () -> Void,
        onAssignCollection: (() -> Void)? = nil,
        onOCR: (() -> Void)? = nil,
        onSmartActions: (() -> Void)? = nil
    ) {
        self.item = item
        self.isSelected = isSelected
        self.quickIndex = quickIndex
        self.onSelect = onSelect
        self.onPin = onPin
        self.onFavorite = onFavorite
        self.onDelete = onDelete
        self.onAssignCollection = onAssignCollection
        self.onOCR = onOCR
        self.onSmartActions = onSmartActions
    }

    public var body: some View {
        HStack(alignment: .center, spacing: 10) {
            // Main clickable content area
            Button(action: onSelect) {
                HStack(alignment: .center, spacing: 11) {
                    // Content Type Icon or Thumbnail
                    if item.contentType == .image,
                       let thumbPath = item.thumbnailPath,
                       let nsImage = ImageStorageManager.shared.loadImage(at: thumbPath) {
                        Image(nsImage: nsImage)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 34, height: 34)
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .stroke(isSelected ? Color.white.opacity(0.4) : Color.secondary.opacity(0.25), lineWidth: 1)
                            )
                    } else {
                        ZStack {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(isSelected ? Color.white.opacity(0.2) : typeColor.opacity(0.15))
                                .frame(width: 32, height: 32)
                            Image(systemName: item.contentType.systemImage)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(isSelected ? .white : typeColor)
                        }
                    }

                    // Text Content & Metadata
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.previewText)
                            .font(.system(size: 13, weight: .medium))
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                            .foregroundColor(isSelected ? .white : .primary)

                        // Subtitle metadata
                        HStack(spacing: 5) {
                            if let app = item.applicationName, !app.isEmpty {
                                Text(app)
                                    .font(.system(size: 11, weight: .regular))
                                    .foregroundColor(isSelected ? Color.white.opacity(0.85) : .secondary)
                                Text("•")
                                    .font(.system(size: 9))
                                    .foregroundColor(isSelected ? Color.white.opacity(0.5) : Color.secondary.opacity(0.6))
                            }

                            Text(timeAgo(date: item.lastCopiedAt))
                                .font(.system(size: 11, weight: .regular))
                                .foregroundColor(isSelected ? Color.white.opacity(0.85) : .secondary)

                            if let subtype = item.contentSubtype {
                                Text("•")
                                    .font(.system(size: 9))
                                    .foregroundColor(isSelected ? Color.white.opacity(0.5) : Color.secondary.opacity(0.6))
                                Text(subtype)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(isSelected ? .white : typeColor)
                            }

                            if item.byteSize > 0 && item.contentType == .image {
                                Text("•")
                                    .font(.system(size: 9))
                                    .foregroundColor(isSelected ? Color.white.opacity(0.5) : Color.secondary.opacity(0.6))
                                Text(formatByteSize(item.byteSize))
                                    .font(.system(size: 11, weight: .regular))
                                    .foregroundColor(isSelected ? Color.white.opacity(0.85) : .secondary)
                            }

                            if item.collectionId != nil {
                                Text("•")
                                    .font(.system(size: 9))
                                    .foregroundColor(isSelected ? Color.white.opacity(0.5) : Color.secondary.opacity(0.6))
                                HStack(spacing: 2) {
                                    Image(systemName: "folder.fill")
                                        .font(.system(size: 8))
                                    Text("Collection")
                                        .font(.system(size: 10, weight: .medium))
                                }
                                .foregroundColor(isSelected ? .white : .blue)
                            }
                        }
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Spacer(minLength: 4)

            // Right side: Quick Action Buttons (revealed on hover or selection) AND Badges
            HStack(spacing: 6) {
                if isHovered || isSelected {
                    // Action buttons appear smoothly when row is hovered or selected
                    HStack(spacing: 3) {
                        if item.contentType == .image, let onOCR = onOCR {
                            Button(action: onOCR) {
                                HStack(spacing: 2) {
                                    Image(systemName: item.textContent != nil ? "text.badge.checkmark" : "text.viewfinder")
                                        .font(.system(size: 10))
                                    Text(item.textContent != nil ? "OCR" : "Scan")
                                        .font(.system(size: 9, weight: .semibold))
                                }
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2.5)
                                .background(
                                    Capsule().fill(
                                        isSelected ? Color.white.opacity(0.25) : (item.textContent != nil ? Color.green.opacity(0.18) : Color.secondary.opacity(0.15))
                                    )
                                )
                                .foregroundColor(
                                    isSelected ? .white : (item.textContent != nil ? .green : .primary)
                                )
                            }
                            .buttonStyle(.plain)
                            .help(item.textContent != nil ? "Re-extract / Copy text with OCR" : "Extract text with OCR")
                        }

                        if item.textContent != nil, let onSmart = onSmartActions {
                            Button(action: onSmart) {
                                Image(systemName: "wand.and.stars")
                                    .font(.system(size: 11))
                                    .foregroundColor(isSelected ? .white : .purple)
                                    .frame(width: 22, height: 22)
                                    .background(Circle().fill(isSelected ? Color.white.opacity(0.2) : Color.purple.opacity(0.12)))
                            }
                            .buttonStyle(.plain)
                            .help("Smart Actions (Clean URL, Format, Summarize, Case)")
                        }

                        if let onColl = onAssignCollection {
                            Button(action: onColl) {
                                Image(systemName: item.collectionId != nil ? "folder.fill" : "folder.badge.plus")
                                    .font(.system(size: 11))
                                    .foregroundColor(isSelected ? .white : (item.collectionId != nil ? .blue : .secondary))
                                    .frame(width: 22, height: 22)
                                    .background(Circle().fill(isSelected ? Color.white.opacity(0.2) : Color.secondary.opacity(0.12)))
                            }
                            .buttonStyle(.plain)
                            .help(item.collectionId != nil ? "Manage Collection" : "Add to Collection")
                        }

                        Button(action: onPin) {
                            Image(systemName: item.isPinned ? "pin.fill" : "pin")
                                .font(.system(size: 11))
                                .foregroundColor(isSelected ? .white : (item.isPinned ? .orange : .secondary))
                                .frame(width: 22, height: 22)
                                .background(Circle().fill(isSelected ? Color.white.opacity(0.2) : (item.isPinned ? Color.orange.opacity(0.12) : Color.secondary.opacity(0.12))))
                        }
                        .buttonStyle(.plain)
                        .help(item.isPinned ? "Unpin item" : "Pin to top")

                        Button(action: onFavorite) {
                            Image(systemName: item.isFavorite ? "star.fill" : "star")
                                .font(.system(size: 11))
                                .foregroundColor(isSelected ? .white : (item.isFavorite ? .yellow : .secondary))
                                .frame(width: 22, height: 22)
                                .background(Circle().fill(isSelected ? Color.white.opacity(0.2) : (item.isFavorite ? Color.yellow.opacity(0.15) : Color.secondary.opacity(0.12))))
                        }
                        .buttonStyle(.plain)
                        .help(item.isFavorite ? "Unfavorite" : "Favorite")

                        Button(action: onDelete) {
                            Image(systemName: "trash")
                                .font(.system(size: 11))
                                .foregroundColor(isSelected ? .white : .secondary)
                                .frame(width: 22, height: 22)
                                .background(Circle().fill(isSelected ? Color.white.opacity(0.2) : Color.secondary.opacity(0.12)))
                        }
                        .buttonStyle(.plain)
                        .help("Delete item")
                    }
                    .transition(.opacity)
                } else {
                    // Resting state: Only show clean status indicators
                    HStack(spacing: 5) {
                        if item.isPinned {
                            Image(systemName: "pin.fill")
                                .font(.system(size: 10))
                                .foregroundColor(.orange)
                        }

                        if item.isFavorite {
                            Image(systemName: "star.fill")
                                .font(.system(size: 10))
                                .foregroundColor(.yellow)
                        }

                        if item.copyCount > 1 {
                            Text("×\(item.copyCount)")
                                .font(.system(size: 10, weight: .bold))
                                .padding(.horizontal, 4)
                                .padding(.vertical, 1.5)
                                .background(Capsule().fill(Color.secondary.opacity(0.15)))
                                .foregroundColor(.secondary)
                        }
                    }
                }

                // Quick Paste shortcut indicator badge (⌘1..⌘9)
                if let idx = quickIndex {
                    Text("⌘\(idx)")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(isSelected ? Color.white.opacity(0.25) : Color.secondary.opacity(0.12))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .stroke(isSelected ? Color.white.opacity(0.4) : Color.secondary.opacity(0.2), lineWidth: 0.6)
                        )
                        .foregroundColor(isSelected ? .white : .secondary)
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isSelected ? Color.blue.opacity(0.9) : (isHovered ? Color.secondary.opacity(0.1) : Color.clear))
        )
        .animation(.easeInOut(duration: 0.12), value: isHovered)
        .animation(.easeInOut(duration: 0.12), value: isSelected)
        .onHover { inside in
            isHovered = inside
        }
    }

    private var typeColor: Color {
        switch item.contentType {
        case .text: return .blue
        case .url: return .purple
        case .code: return .green
        case .email: return .orange
        case .phone: return .teal
        case .ip: return .indigo
        case .json, .xml: return .pink
        case .sql: return .cyan
        case .markdown: return .mint
        case .shell: return .yellow
        case .image: return .red
        default: return .gray
        }
    }

    private func timeAgo(date: Date) -> String {
        let seconds = -Int(date.timeIntervalSinceNow)
        if seconds < 60 {
            return "just now"
        } else if seconds < 3600 {
            return "\(seconds / 60)m ago"
        } else if seconds < 86400 {
            return "\(seconds / 3600)h ago"
        } else {
            return "\(seconds / 86400)d ago"
        }
    }

    private func formatByteSize(_ bytes: Int) -> String {
        if bytes < 1024 { return "\(bytes) B" }
        let kb = Double(bytes) / 1024.0
        if kb < 1024 { return String(format: "%.1f KB", kb) }
        let mb = kb / 1024.0
        return String(format: "%.1f MB", mb)
    }
}
