import SwiftUI
import MemoryClipCore

public struct FilterTabsView: View {
    @Binding public var activeFilter: ItemFilter
    public let collections: [ClipCollection]
    public let onSelectFilter: (ItemFilter) -> Void

    public init(
        activeFilter: Binding<ItemFilter>,
        collections: [ClipCollection],
        onSelectFilter: @escaping (ItemFilter) -> Void
    ) {
        self._activeFilter = activeFilter
        self.collections = collections
        self.onSelectFilter = onSelectFilter
    }

    private let standardFilters: [ItemFilter] = [
        .all,
        .images,
        .links,
        .code,
        .text,
        .pinned,
        .favorites
    ]

    public var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(standardFilters, id: \.self) { filter in
                    Button(action: {
                        activeFilter = filter
                        onSelectFilter(filter)
                    }) {
                        HStack(spacing: 5) {
                            Image(systemName: filter.icon)
                                .font(.system(size: 10, weight: .semibold))
                            Text(filter.title)
                                .font(.system(size: 11, weight: activeFilter == filter ? .semibold : .regular))
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4.5)
                        .background(
                            Capsule().fill(
                                activeFilter == filter ? Color.blue : Color.secondary.opacity(0.12)
                            )
                        )
                        .foregroundColor(activeFilter == filter ? .white : .primary)
                    }
                    .buttonStyle(.plain)
                }

                // Collections Dropdown
                if !collections.isEmpty {
                    Menu {
                        ForEach(collections, id: \.id) { col in
                            Button(action: {
                                if let cid = col.id {
                                    activeFilter = .collection(cid)
                                    onSelectFilter(.collection(cid))
                                }
                            }) {
                                Label(col.name, systemImage: col.icon ?? "folder")
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "folder")
                                .font(.system(size: 10))
                            Text(collectionTitle)
                                .font(.system(size: 11))
                            Image(systemName: "chevron.down")
                                .font(.system(size: 8))
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4.5)
                        .background(
                            Capsule().fill(
                                isCollectionActive ? Color.blue : Color.secondary.opacity(0.12)
                            )
                        )
                        .foregroundColor(isCollectionActive ? .white : .primary)
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
        }
    }

    private var isCollectionActive: Bool {
        if case .collection = activeFilter { return true }
        return false
    }

    private var collectionTitle: String {
        if case .collection(let cid) = activeFilter,
           let col = collections.first(where: { $0.id == cid }) {
            return col.name
        }
        return "Collections"
    }
}
