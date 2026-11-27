import SwiftUI
import MemoryClipCore

public struct ManageCollectionsView: View {
    public let item: ClipboardItem
    @ObservedObject public var viewModel: ClipboardViewModel
    public let onDismiss: () -> Void

    @State private var newCollectionName: String = ""
    @State private var isCreating: Bool = false

    public init(item: ClipboardItem, viewModel: ClipboardViewModel, onDismiss: @escaping () -> Void) {
        self.item = item
        self.viewModel = viewModel
        self.onDismiss = onDismiss
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Assign to Collection", systemImage: "folder.badge.gearshape")
                    .font(.system(size: 14, weight: .bold))
                Spacer()
                Button("Done") {
                    onDismiss()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }

            Text("Select a collection for this clipboard snippet:")
                .font(.system(size: 12))
                .foregroundColor(.secondary)

            // Collection List
            ScrollView {
                VStack(spacing: 4) {
                    // Option to remove from collection
                    if item.collectionId != nil {
                        Button(action: {
                            viewModel.assignItem(item, toCollection: nil)
                            onDismiss()
                        }) {
                            HStack {
                                Image(systemName: "xmark.circle")
                                    .foregroundColor(.red)
                                Text("Remove from Collection")
                                    .foregroundColor(.red)
                                Spacer()
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(RoundedRectangle(cornerRadius: 6).fill(Color.red.opacity(0.08)))
                        }
                        .buttonStyle(.plain)
                    }

                    ForEach(viewModel.collections, id: \.id) { col in
                        Button(action: {
                            viewModel.assignItem(item, toCollection: col.id)
                            onDismiss()
                        }) {
                            HStack(spacing: 8) {
                                Image(systemName: col.icon ?? "folder")
                                    .foregroundColor(.blue)
                                Text(col.name)
                                    .font(.system(size: 13, weight: .medium))
                                Spacer()
                                if item.collectionId == col.id {
                                    Image(systemName: "checkmark")
                                        .foregroundColor(.blue)
                                        .font(.system(size: 12, weight: .bold))
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(item.collectionId == col.id ? Color.blue.opacity(0.12) : Color.secondary.opacity(0.06))
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(maxHeight: 180)

            Divider()

            // Create New Collection
            if isCreating {
                HStack(spacing: 8) {
                    TextField("Collection Name (e.g. Work, Snippets)", text: $newCollectionName)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 12))

                    Button("Save") {
                        let trimmed = newCollectionName.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !trimmed.isEmpty {
                            viewModel.createCollection(name: trimmed)
                            newCollectionName = ""
                            isCreating = false
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)

                    Button("Cancel") {
                        isCreating = false
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11))
                }
            } else {
                Button(action: { isCreating = true }) {
                    Label("Create New Collection...", systemImage: "plus")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.accentColor)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .frame(width: 320)
        .background(VisualEffectView(material: .popover, blendingMode: .behindWindow))
    }
}
