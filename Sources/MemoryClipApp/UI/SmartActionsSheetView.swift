import SwiftUI
import MemoryClipCore

public struct SmartActionsSheetView: View {
    public let item: ClipboardItem
    public let onApplyTransformation: (String) -> Void
    public let onClose: () -> Void

    @State private var selectedTab: Int = 0
    @State private var transformedText: String = ""
    @State private var actionMessage: String? = nil
    @State private var extractedEntities: [ExtractedEntity] = []
    @State private var summaryPoints: [String] = []

    public init(
        item: ClipboardItem,
        onApplyTransformation: @escaping (String) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.item = item
        self.onApplyTransformation = onApplyTransformation
        self.onClose = onClose
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(spacing: 8) {
                Image(systemName: "wand.and.stars")
                    .foregroundColor(.purple)
                    .font(.system(size: 14, weight: .bold))
                Text("Smart Actions")
                    .font(.system(size: 13, weight: .bold))
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.secondary)
                        .font(.system(size: 14))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color(NSColor.windowBackgroundColor).opacity(0.8))

            Divider()

            // Main Actions ScrollView
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    // Preview Card
                    VStack(alignment: .leading, spacing: 4) {
                        Text("ORIGINAL CONTENT")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(.secondary)
                        Text(item.previewText)
                            .font(.system(size: 11, design: .monospaced))
                            .lineLimit(3)
                            .foregroundColor(.primary)
                            .padding(8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 6).fill(Color.secondary.opacity(0.08)))
                    }

                    // 1. URL Actions
                    if item.contentType == .url || item.sourceUrl != nil {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("URL TOOLS")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(.secondary)

                            Button(action: cleanURL) {
                                Label("Strip Tracking Parameters (Clean URL)", systemImage: "shield.checkerboard")
                                    .font(.system(size: 11))
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.blue)
                        }
                    }

                    // 2. Code & Formatting
                    if item.contentType == .json || (item.textContent?.hasPrefix("{") == true) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("JSON TOOLS")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(.secondary)

                            Button(action: formatJSON) {
                                Label("Format & Pretty-Print JSON", systemImage: "curlybraces")
                                    .font(.system(size: 11))
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.purple)
                        }
                    }

                    if item.contentType == .sql || item.textContent?.uppercased().contains("SELECT ") == true {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("SQL TOOLS")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(.secondary)

                            Button(action: formatSQL) {
                                Label("Format SQL Clauses", systemImage: "cylinder")
                                    .font(.system(size: 11))
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.cyan)
                        }
                    }

                    // 3. Case Conversion
                    VStack(alignment: .leading, spacing: 6) {
                        Text("CASE TRANSFORMATION")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(.secondary)

                        HStack(spacing: 6) {
                            ForEach([CaseType.camelCase, .snakeCase, .kebabCase, .uppercase, .titleCase], id: \.self) { cType in
                                Button(action: { convertCase(to: cType) }) {
                                    Text(cType.rawValue)
                                        .font(.system(size: 10))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 3)
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                    }

                    // 4. Summarization (Apple NaturalLanguage)
                    if let text = item.textContent, text.count > 100 {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("LOCAL EXTRACTIVE SUMMARIZER")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(.secondary)

                            Button(action: summarizeText) {
                                Label("Extract Key Points (Local AI)", systemImage: "text.quote")
                                    .font(.system(size: 11))
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.orange)

                            if !summaryPoints.isEmpty {
                                VStack(alignment: .leading, spacing: 4) {
                                    ForEach(summaryPoints, id: \.self) { pt in
                                        HStack(alignment: .top, spacing: 4) {
                                            Text("•")
                                                .foregroundColor(.orange)
                                            Text(pt)
                                                .font(.system(size: 11))
                                        }
                                    }
                                }
                                .padding(8)
                                .background(RoundedRectangle(cornerRadius: 6).fill(Color.orange.opacity(0.08)))
                            }
                        }
                    }

                    // 5. Entity Extraction
                    if let text = item.textContent {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("EXTRACTED ENTITIES")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundColor(.secondary)
                                Spacer()
                                Button("Extract") {
                                    extractedEntities = EntityExtractionService.shared.extractAll(from: text)
                                }
                                .buttonStyle(.plain)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(.blue)
                            }

                            if !extractedEntities.isEmpty {
                                ForEach(extractedEntities) { ent in
                                    HStack {
                                        Image(systemName: ent.icon)
                                            .font(.system(size: 10))
                                            .foregroundColor(.blue)
                                        Text(ent.type)
                                            .font(.system(size: 9, weight: .bold))
                                            .foregroundColor(.secondary)
                                        Text(ent.value)
                                            .font(.system(size: 11, design: .monospaced))
                                            .lineLimit(1)
                                        Spacer()
                                        Button("Copy") {
                                            copyResult(ent.value, message: "Copied \(ent.type)!")
                                        }
                                        .buttonStyle(.plain)
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(.blue)
                                    }
                                    .padding(.vertical, 2)
                                }
                            }
                        }
                    }

                    // 6. Base64
                    VStack(alignment: .leading, spacing: 6) {
                        Text("BASE64 UTILITY")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(.secondary)

                        HStack(spacing: 8) {
                            Button("Encode Base64") {
                                if let text = item.textContent {
                                    let res = SmartTextService.shared.base64Encode(text)
                                    copyResult(res, message: "Base64 Encoded & Copied!")
                                }
                            }
                            .buttonStyle(.bordered)
                            .font(.system(size: 10))

                            Button("Decode Base64") {
                                if let text = item.textContent,
                                   let res = SmartTextService.shared.base64Decode(text) {
                                    copyResult(res, message: "Base64 Decoded & Copied!")
                                } else {
                                    actionMessage = "Invalid Base64 string"
                                }
                            }
                            .buttonStyle(.bordered)
                            .font(.system(size: 10))
                        }
                    }
                }
                .padding(14)
            }

            Divider()

            // Footer notification
            if let msg = actionMessage {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.green)
                    Text(msg)
                        .font(.system(size: 11, weight: .medium))
                    Spacer()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Color.green.opacity(0.12))
            }
        }
        .frame(width: 440, height: 420)
        .background(VisualEffectView(material: .hudWindow, blendingMode: .behindWindow))
        .onAppear {
            if let text = item.textContent {
                extractedEntities = EntityExtractionService.shared.extractAll(from: text)
            }
        }
    }

    // MARK: - Action Handlers

    private func cleanURL() {
        guard let text = item.textContent ?? item.sourceUrl else { return }
        let cleaned = SmartTextService.shared.cleanURL(text)
        copyResult(cleaned, message: "Cleaned tracking parameters & copied!")
    }

    private func formatJSON() {
        guard let text = item.textContent else { return }
        if let formatted = SmartTextService.shared.formatJSON(text) {
            copyResult(formatted, message: "Formatted JSON & copied!")
        } else {
            actionMessage = "Invalid JSON syntax"
        }
    }

    private func formatSQL() {
        guard let text = item.textContent else { return }
        let formatted = SmartTextService.shared.formatSQL(text)
        copyResult(formatted, message: "Formatted SQL & copied!")
    }

    private func convertCase(to cType: CaseType) {
        guard let text = item.textContent else { return }
        let result = SmartTextService.shared.convertCase(text, to: cType)
        copyResult(result, message: "Converted to \(cType.rawValue) & copied!")
    }

    private func summarizeText() {
        guard let text = item.textContent else { return }
        summaryPoints = LocalSummarizerService.shared.summarize(text: text, maxSentences: 3)
        let summaryText = summaryPoints.map { "• \($0)" }.joined(separator: "\n")
        copyResult(summaryText, message: "Summarized into 3 key points & copied!")
    }

    private func copyResult(_ text: String, message: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        actionMessage = message
        onApplyTransformation(text)
    }
}
