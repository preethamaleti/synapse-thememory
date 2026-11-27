import SwiftUI
import AppKit
import MemoryClipCore

public final class ClipboardViewModel: ObservableObject {
    @Published public var items: [ClipboardItem] = []
    @Published public var searchText: String = "" {
        didSet {
            performSearch()
        }
    }
    @Published public var activeFilter: ItemFilter = .all
    @Published public var collections: [ClipCollection] = []
    @Published public var excludedApps: [ExcludedApp] = []
    @Published public var selectedIndex: Int = 0
    @Published public var itemCount: Int = 0
    @Published public var toastMessage: String? = nil
    @Published public var isAccessibilityGranted: Bool = AXIsProcessTrusted()
    @Published public var selectedItemForCollection: ClipboardItem? = nil
    @Published public var isShowingSettings: Bool = false
    @Published public var selectedItemForSmartActions: ClipboardItem? = nil

    public let repository: ClipboardRepository
    public var onPasteRequested: ((ClipboardItem) -> Void)?
    public var onCloseRequested: (() -> Void)?
    public var onRequestAccessibility: (() -> Void)?

    public init(repository: ClipboardRepository) {
        self.repository = repository
        loadCollections()
        loadExcludedApps()
        refresh()
    }

    public func refresh() {
        checkAccessibility()
        loadCollections()
        do {
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            if query.isEmpty {
                items = try repository.fetchRecent(filter: activeFilter, limit: 100)
            } else {
                items = try repository.search(query: query, filter: activeFilter, limit: 100)
            }
            itemCount = (try? repository.count()) ?? items.count
            if items.isEmpty {
                selectedIndex = 0
            } else if selectedIndex >= items.count {
                selectedIndex = items.count - 1
            }
        } catch {
            print("[MemoryClip] Error refreshing items: \(error)")
        }
    }

    public func checkAccessibility() {
        isAccessibilityGranted = AXIsProcessTrusted()
    }

    private func performSearch() {
        refresh()
        selectedIndex = 0
    }

    public func setFilter(_ filter: ItemFilter) {
        activeFilter = filter
        refresh()
        selectedIndex = 0
    }

    public func moveSelectionUp() {
        guard !items.isEmpty else { return }
        if selectedIndex > 0 {
            selectedIndex -= 1
        } else {
            selectedIndex = items.count - 1 // Wrap to bottom
        }
    }

    public func moveSelectionDown() {
        guard !items.isEmpty else { return }
        if selectedIndex < items.count - 1 {
            selectedIndex += 1
        } else {
            selectedIndex = 0 // Wrap to top
        }
    }

    public func pasteSelected() {
        guard selectedIndex >= 0 && selectedIndex < items.count else { return }
        let item = items[selectedIndex]
        pasteItem(item)
    }

    public func pasteItemAtQuickIndex(number: Int) {
        let arrayIndex = number - 1
        guard arrayIndex >= 0 && arrayIndex < items.count else { return }
        let item = items[arrayIndex]
        pasteItem(item)
    }

    public func pasteItem(_ item: ClipboardItem) {
        showToast("Pasting...")
        onPasteRequested?(item)
    }

    public func togglePin(_ item: ClipboardItem) {
        guard let id = item.id else { return }
        do {
            let isNowPinned = try repository.togglePin(id: id)
            showToast(isNowPinned ? "📌 Pinned to top" : "Unpinned")
            refresh()
        } catch {
            showToast("Failed to pin: \(error.localizedDescription)")
        }
    }

    public func toggleFavorite(_ item: ClipboardItem) {
        guard let id = item.id else { return }
        do {
            let isNowFav = try repository.toggleFavorite(id: id)
            showToast(isNowFav ? "⭐ Added to Favorites" : "Removed from Favorites")
            refresh()
        } catch {
            showToast("Failed to favorite: \(error.localizedDescription)")
        }
    }

    public func deleteItem(_ item: ClipboardItem) {
        guard let id = item.id else { return }
        do {
            try repository.delete(id: id)
            showToast("🗑️ Item deleted")
            refresh()
        } catch {
            showToast("Failed to delete: \(error.localizedDescription)")
        }
    }

    public func clearHistory() {
        do {
            try repository.clearHistory(keepPinnedAndFavorites: true)
            showToast("🧹 Cleared non-pinned items")
            refresh()
        } catch {
            showToast("Failed to clear: \(error.localizedDescription)")
        }
    }

    // MARK: - Collections Operations

    public func loadCollections() {
        collections = (try? repository.fetchCollections()) ?? []
    }

    public func createCollection(name: String) {
        _ = try? repository.createCollection(name: name)
        loadCollections()
        refresh()
    }

    public func assignItem(_ item: ClipboardItem, toCollection collectionId: Int64?) {
        guard let id = item.id else { return }
        try? repository.assignItem(id: id, toCollection: collectionId)
        refresh()
    }

    // MARK: - Excluded Apps Operations

    public func loadExcludedApps() {
        excludedApps = (try? repository.fetchExcludedApps()) ?? []
    }

    public func addExcludedApp(bundleId: String, displayName: String) {
        try? repository.addExcludedApp(bundleId: bundleId, displayName: displayName)
        loadExcludedApps()
    }

    public func removeExcludedApp(bundleId: String) {
        try? repository.removeExcludedApp(bundleId: bundleId)
        loadExcludedApps()
    }

    // MARK: - Retention Purge

    public func runRetentionPurge(retentionDays: Int, maxItems: Int) -> Int {
        var purged = 0
        if retentionDays > 0 {
            purged += (try? repository.purgeExpired(retentionDays: retentionDays)) ?? 0
        }
        if maxItems > 0 {
            purged += (try? repository.enforceStorageLimit(maxItems: maxItems)) ?? 0
        }
        refresh()
        return purged
    }

    // MARK: - Advanced Search Helpers

    public func removeSearchOperator(prefix: String) {
        let tokens = searchText.split(separator: " ")
        let remaining = tokens.filter { !$0.lowercased().hasPrefix(prefix.lowercased()) }
        searchText = remaining.joined(separator: " ")
    }

    // MARK: - On-Demand OCR

    public func extractTextOCR(for item: ClipboardItem) {
        guard item.contentType == .image, let binPath = item.binaryPath else { return }
        let fullURL = ImageStorageManager.shared.resolveURL(for: binPath)

        showToast("Extracting text with Vision...")
        Task {
            do {
                let recognizedText = try await OCRService.shared.extractText(from: fullURL)
                let trimmed = recognizedText.trimmingCharacters(in: .whitespacesAndNewlines)
                if trimmed.isEmpty {
                    await MainActor.run {
                        self.showToast("No text detected in image")
                    }
                } else {
                    if let id = item.id {
                        try self.repository.updateOCRText(id: id, text: trimmed)
                    }
                    await MainActor.run {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(trimmed, forType: .string)
                        self.refresh()
                        self.showToast("Copied OCR text (\(trimmed.count) chars)!")
                    }
                }
            } catch {
                await MainActor.run {
                    self.showToast("OCR failed: \(error.localizedDescription)")
                }
            }
        }
    }

    public func showToast(_ message: String) {
        toastMessage = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            if self?.toastMessage == message {
                self?.toastMessage = nil
            }
        }
    }
}

public struct ClipboardWindowView: View {
    @ObservedObject public var viewModel: ClipboardViewModel

    public init(viewModel: ClipboardViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Search Header using custom SearchFieldView
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(.secondary)

                SearchFieldView(
                    text: $viewModel.searchText,
                    placeholder: "Search or filter (app:Safari, type:code, is:pinned)...",
                    onUpArrow: {
                        viewModel.moveSelectionUp()
                    },
                    onDownArrow: {
                        viewModel.moveSelectionDown()
                    },
                    onEnter: {
                        viewModel.pasteSelected()
                    },
                    onEscape: {
                        viewModel.onCloseRequested?()
                    },
                    onNumberShortcut: { num in
                        viewModel.pasteItemAtQuickIndex(number: num)
                    }
                )
                .frame(height: 22)

                if !viewModel.searchText.isEmpty {
                    Button(action: {
                        viewModel.searchText = ""
                    }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 14))
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }

                Text("\(viewModel.items.count) items")
                    .font(.system(size: 11, weight: .regular))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.secondary.opacity(0.12)))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(Color(NSColor.windowBackgroundColor).opacity(0.85))

            // Accessibility Permission Alert Banner (if Auto-Paste not yet authorized)
            if !viewModel.isAccessibilityGranted {
                Button(action: {
                    viewModel.onRequestAccessibility?()
                }) {
                    HStack(spacing: 7) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 11))
                            .foregroundColor(.orange)
                        Text("Auto-Paste requires Accessibility permission. Click to enable in System Settings.")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.primary)
                        Spacer()
                        Text("Enable →")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.blue)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(Color.orange.opacity(0.12))
                }
                .buttonStyle(.plain)
            }

            // Active Search Operator Filter Pills
            let parsedQuery = SearchQueryParser.parse(viewModel.searchText)
            if parsedQuery.appName != nil || parsedQuery.contentType != nil || parsedQuery.isPinned != nil || parsedQuery.isFavorite != nil || parsedQuery.hasOCR != nil {
                HStack(spacing: 6) {
                    Text("Filters:")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.secondary)

                    if let app = parsedQuery.appName {
                        ActiveOperatorPill(title: "App: \(app)") {
                            viewModel.removeSearchOperator(prefix: "app:")
                        }
                    }
                    if let type = parsedQuery.contentType {
                        ActiveOperatorPill(title: "Type: \(type.displayName)") {
                            viewModel.removeSearchOperator(prefix: "type:")
                        }
                    }
                    if let pinned = parsedQuery.isPinned, pinned {
                        ActiveOperatorPill(title: "📌 Pinned") {
                            viewModel.removeSearchOperator(prefix: "is:pinned")
                        }
                    }
                    if let fav = parsedQuery.isFavorite, fav {
                        ActiveOperatorPill(title: "⭐ Favorite") {
                            viewModel.removeSearchOperator(prefix: "is:fav")
                        }
                    }
                    if let ocr = parsedQuery.hasOCR, ocr {
                        ActiveOperatorPill(title: "🖼️ OCR") {
                            viewModel.removeSearchOperator(prefix: "has:ocr")
                        }
                    }
                    Spacer()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 4)
                .background(Color.blue.opacity(0.08))
            }

            // Category Filter Tabs
            FilterTabsView(
                activeFilter: $viewModel.activeFilter,
                collections: viewModel.collections,
                onSelectFilter: { filter in
                    viewModel.setFilter(filter)
                }
            )
            .background(Color(NSColor.windowBackgroundColor).opacity(0.5))

            // Accessibility Warning Banner if auto-paste permission not granted
            if !viewModel.isAccessibilityGranted {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.orange)
                        .font(.system(size: 11))
                    Text("Auto-Paste requires Accessibility permission.")
                        .font(.system(size: 11))
                        .foregroundColor(.primary)
                    Spacer()
                    Button("Enable Auto-Paste") {
                        viewModel.onRequestAccessibility?()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.orange)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(Color.orange.opacity(0.12))
            }

            Divider()

            // List of items
            if viewModel.items.isEmpty {
                VStack(spacing: 12) {
                    Spacer()
                    Image(systemName: "clipboard")
                        .font(.system(size: 36))
                        .foregroundColor(.secondary.opacity(0.6))
                    Text(emptyTitle)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.secondary)
                    Text(emptySubtitle)
                        .font(.system(size: 12))
                        .foregroundColor(.secondary.opacity(0.8))
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 4) {
                            ForEach(0..<viewModel.items.count, id: \.self) { index in
                                let item = viewModel.items[index]
                                ClipboardItemRow(
                                    item: item,
                                    isSelected: index == viewModel.selectedIndex,
                                    quickIndex: index < 9 ? (index + 1) : nil,
                                    onSelect: {
                                        viewModel.selectedIndex = index
                                        viewModel.pasteItem(item)
                                    },
                                    onPin: { viewModel.togglePin(item) },
                                    onFavorite: { viewModel.toggleFavorite(item) },
                                    onDelete: { viewModel.deleteItem(item) },
                                    onAssignCollection: {
                                        viewModel.selectedItemForCollection = item
                                    },
                                    onOCR: {
                                        viewModel.extractTextOCR(for: item)
                                    },
                                    onSmartActions: {
                                        viewModel.selectedItemForSmartActions = item
                                    }
                                )
                                .id(index)
                            }
                        }
                        .padding(.vertical, 6)
                        .padding(.horizontal, 6)
                    }
                    .onChange(of: viewModel.selectedIndex) { newIndex in
                        withAnimation(.easeInOut(duration: 0.08)) {
                            proxy.scrollTo(newIndex, anchor: nil)
                        }
                    }
                }
            }

            Divider()
                .opacity(0.5)

            // Footer Toolbar & Status Bar
            HStack(spacing: 10) {
                // Keyboard shortcut hints
                HStack(spacing: 10) {
                    HStack(spacing: 3) {
                        MiniKeyCap(text: "↵")
                        Text("Paste")
                            .font(.system(size: 10.5))
                            .foregroundColor(.secondary)
                    }

                    HStack(spacing: 3) {
                        MiniKeyCap(text: "↑↓")
                        Text("Select")
                            .font(.system(size: 10.5))
                            .foregroundColor(.secondary)
                    }

                    HStack(spacing: 3) {
                        MiniKeyCap(text: "⌘1..9")
                        Text("Quick Paste")
                            .font(.system(size: 10.5))
                            .foregroundColor(.secondary)
                    }

                    HStack(spacing: 3) {
                        MiniKeyCap(text: "Esc")
                        Text("Close")
                            .font(.system(size: 10.5))
                            .foregroundColor(.secondary)
                    }
                }

                if let toast = viewModel.toastMessage {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.green)
                            .font(.system(size: 10))
                        Text(toast)
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(.primary)
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2.5)
                    .background(Capsule().fill(Color.green.opacity(0.15)))
                    .transition(.opacity)
                }

                Spacer()

                // Clear history button
                Button(action: {
                    viewModel.clearHistory()
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: "trash")
                            .font(.system(size: 10))
                        Text("Clear History")
                            .font(.system(size: 10.5, weight: .medium))
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3.5)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Color.secondary.opacity(0.1))
                    )
                    .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .help("Clear non-pinned clipboard items")

                // Preferences button
                Button(action: {
                    viewModel.isShowingSettings = true
                }) {
                    Image(systemName: "gearshape")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .frame(width: 22, height: 22)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(Color.secondary.opacity(0.1))
                        )
                }
                .buttonStyle(.plain)
                .help("Preferences & Storage Policy")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Color(NSColor.windowBackgroundColor).opacity(0.75))
        }
        .frame(width: 560, height: 480)
        .background(VisualEffectView(material: .hudWindow, blendingMode: .behindWindow))
        .popover(item: $viewModel.selectedItemForCollection) { item in
            ManageCollectionsView(item: item, viewModel: viewModel) {
                viewModel.selectedItemForCollection = nil
            }
        }
        .popover(item: $viewModel.selectedItemForSmartActions) { item in
            SmartActionsSheetView(item: item, onApplyTransformation: { transformed in
                viewModel.showToast("Action applied & copied!")
            }) {
                viewModel.selectedItemForSmartActions = nil
            }
        }
        .sheet(isPresented: $viewModel.isShowingSettings) {
            SettingsView(viewModel: viewModel) {
                viewModel.isShowingSettings = false
            }
        }
        .onAppear {
            viewModel.checkAccessibility()
            viewModel.loadCollections()
        }
    }

    private var emptyTitle: String {
        if !viewModel.searchText.isEmpty {
            return "No results found"
        }
        switch viewModel.activeFilter {
        case .all: return "No clipboard history yet"
        case .images: return "No copied images yet"
        case .links: return "No copied links found"
        case .code: return "No code snippets found"
        case .text: return "No plain text found"
        case .pinned: return "No pinned items"
        case .favorites: return "No favorites yet"
        case .collection: return "No items in this collection"
        }
    }

    private var emptySubtitle: String {
        if !viewModel.searchText.isEmpty {
            return "Try searching with different keywords"
        }
        switch viewModel.activeFilter {
        case .all: return "Copy something in any app to see it here"
        case .images: return "Copy an image or screenshot to see it here"
        case .pinned: return "Hover over any item and click 📌 to pin it to top"
        case .favorites: return "Hover over any item and click ⭐ to favorite it"
        case .collection: return "Click the folder icon on any item to add it here"
        default: return "Items of this category will appear here automatically"
        }
    }
}

// macOS Frosted Glass Background
public struct VisualEffectView: NSViewRepresentable {
    public let material: NSVisualEffectView.Material
    public let blendingMode: NSVisualEffectView.BlendingMode

    public init(material: NSVisualEffectView.Material = .hudWindow, blendingMode: NSVisualEffectView.BlendingMode = .behindWindow) {
        self.material = material
        self.blendingMode = blendingMode
    }

    public func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        return view
    }

    public func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}

public struct ActiveOperatorPill: View {
    public let title: String
    public let onRemove: () -> Void

    public var body: some View {
        HStack(spacing: 4) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
            Button(action: onRemove) {
                Image(systemName: "xmark")
                    .font(.system(size: 8, weight: .bold))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2.5)
        .background(Capsule().fill(Color.blue.opacity(0.18)))
        .foregroundColor(.blue)
    }
}

public struct MiniKeyCap: View {
    public let text: String

    public init(text: String) {
        self.text = text
    }

    public var body: some View {
        Text(text)
            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
            .foregroundColor(.secondary)
            .padding(.horizontal, 4)
            .padding(.vertical, 1.5)
            .background(
                RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                    .fill(Color.secondary.opacity(0.12))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                    .stroke(Color.secondary.opacity(0.2), lineWidth: 0.5)
            )
    }
}
