import SwiftUI
import MemoryClipCore

public enum SettingsTab: String, CaseIterable, Identifiable {
    case general = "General"
    case privacy = "Privacy"
    case storage = "Storage"
    case about = "About"

    public var id: String { rawValue }

    public var icon: String {
        switch self {
        case .general: return "gearshape.fill"
        case .privacy: return "hand.raised.fill"
        case .storage: return "internaldrive.fill"
        case .about: return "info.circle.fill"
        }
    }
}

public struct SettingsView: View {
    @ObservedObject public var viewModel: ClipboardViewModel
    public let onDismiss: () -> Void

    @State private var selectedTab: SettingsTab = .general

    // General settings
    @State private var launchAtLogin: Bool = LaunchAtLoginManager.shared.isEnabled
    @State private var pollingInterval: Double = 0.4

    // Excluded apps
    @State private var newAppBundleId: String = ""
    @State private var newAppName: String = ""

    // Storage settings
    @State private var selectedRetentionDays: Int = 30
    @State private var selectedMaxItems: Int = 1000
    @State private var storageMetrics: StorageMetrics? = nil
    @State private var maintenanceMessage: String? = nil

    public init(viewModel: ClipboardViewModel, onDismiss: @escaping () -> Void) {
        self.viewModel = viewModel
        self.onDismiss = onDismiss
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Tab Toolbar Header
            HStack {
                HStack(spacing: 4) {
                    ForEach(SettingsTab.allCases) { tab in
                        Button(action: {
                            selectedTab = tab
                            if tab == .storage {
                                loadMetrics()
                            }
                        }) {
                            HStack(spacing: 5) {
                                Image(systemName: tab.icon)
                                    .font(.system(size: 11))
                                Text(tab.rawValue)
                                    .font(.system(size: 12, weight: selectedTab == tab ? .semibold : .regular))
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(selectedTab == tab ? Color.accentColor.opacity(0.15) : Color.clear)
                            )
                            .foregroundColor(selectedTab == tab ? .accentColor : .secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }

                Spacer()

                Button("Done") {
                    onDismiss()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Color(NSColor.windowBackgroundColor).opacity(0.85))

            Divider()

            // Tab Content
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    switch selectedTab {
                    case .general:
                        generalSettingsView
                    case .privacy:
                        privacySettingsView
                    case .storage:
                        storageSettingsView
                    case .about:
                        aboutSettingsView
                    }
                }
                .padding(18)
            }
        }
        .frame(width: 480, height: 440)
        .background(VisualEffectView(material: .popover, blendingMode: .behindWindow))
        .onAppear {
            launchAtLogin = LaunchAtLoginManager.shared.isEnabled
            loadMetrics()
        }
    }

    // MARK: - General Tab
    private var generalSettingsView: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Launch at Login
            VStack(alignment: .leading, spacing: 6) {
                Text("System Startup")
                    .font(.system(size: 13, weight: .bold))

                HStack {
                    Toggle("Launch Synapse automatically at login", isOn: $launchAtLogin)
                        .toggleStyle(.checkbox)
                        .font(.system(size: 12))
                        .onChange(of: launchAtLogin) { newValue in
                            LaunchAtLoginManager.shared.setEnabled(newValue)
                        }

                    Spacer()

                    let status = LaunchAtLoginManager.shared.status
                    Text(status.rawValue)
                        .font(.system(size: 10, weight: .medium))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(status == .enabled ? Color.green.opacity(0.15) : Color.secondary.opacity(0.12)))
                        .foregroundColor(status == .enabled ? .green : .secondary)
                }

                Text("Runs silently in the menu bar on startup using macOS ServiceManagement.")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }

            Divider()

            // Global Shortcut
            VStack(alignment: .leading, spacing: 8) {
                Text("Keyboard Shortcuts")
                    .font(.system(size: 13, weight: .bold))

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Toggle Clipboard Window:")
                            .font(.system(size: 12))
                        Text("Hold ⌘V for ~350ms")
                            .font(.system(size: 10.5))
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    HStack(spacing: 4) {
                        Text("Hold")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.secondary)
                        KeyCapView(symbol: "⌘")
                        KeyCapView(symbol: "V")
                    }
                }

                HStack {
                    Text("Quick Paste slots (top 1-9 items):")
                        .font(.system(size: 12))
                    Spacer()
                    HStack(spacing: 4) {
                        KeyCapView(symbol: "⌘")
                        KeyCapView(symbol: "1")
                        Text("...")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                        KeyCapView(symbol: "⌘")
                        KeyCapView(symbol: "9")
                    }
                }

                HStack {
                    Text("Navigate items:")
                        .font(.system(size: 12))
                    Spacer()
                    HStack(spacing: 4) {
                        KeyCapView(symbol: "↑")
                        KeyCapView(symbol: "↓")
                    }
                }
            }

            Divider()

            // Accessibility & Auto-Paste
            VStack(alignment: .leading, spacing: 6) {
                Text("Auto-Paste Permission")
                    .font(.system(size: 13, weight: .bold))

                HStack {
                    Text("Direct Paste into active app:")
                        .font(.system(size: 12))
                    Spacer()
                    if viewModel.isAccessibilityGranted {
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.seal.fill")
                                .foregroundColor(.green)
                            Text("Granted")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.green)
                        }
                    } else {
                        Button("Grant Accessibility...") {
                            viewModel.onRequestAccessibility?()
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                }

                Text("When granted, pressing Enter or clicking an item automatically pastes it into your active editor or browser without pressing ⌘V again.")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }
        }
    }

    // MARK: - Privacy Tab
    private var privacySettingsView: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Application Exclusions")
                    .font(.system(size: 13, weight: .bold))
                Text("Clipboard contents copied from these applications will be completely ignored and never saved to the database.")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)

                // Quick add popular security apps
                HStack(spacing: 6) {
                    Text("Presets:")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.secondary)

                    PresetButton(name: "1Password", bundleId: "com.1password.1password", viewModel: viewModel)
                    PresetButton(name: "Bitwarden", bundleId: "com.bitwarden.desktop", viewModel: viewModel)
                    PresetButton(name: "Keychain", bundleId: "com.apple.keychainaccess", viewModel: viewModel)
                    PresetButton(name: "KeePassXC", bundleId: "org.keepassxc.keepassxc", viewModel: viewModel)
                }
                .padding(.vertical, 2)

                // Excluded list
                if viewModel.excludedApps.isEmpty {
                    Text("No excluded applications configured.")
                        .font(.system(size: 11, weight: .regular))
                        .foregroundColor(.secondary)
                        .padding(.vertical, 4)
                } else {
                    VStack(spacing: 4) {
                        ForEach(viewModel.excludedApps, id: \.id) { app in
                            HStack {
                                Image(systemName: "lock.shield.fill")
                                    .foregroundColor(.orange)
                                    .font(.system(size: 11))
                                Text(app.displayName)
                                    .font(.system(size: 12, weight: .medium))
                                Spacer()
                                Text(app.bundleId)
                                    .font(.system(size: 10))
                                    .foregroundColor(.secondary)
                                Button(action: {
                                    viewModel.removeExcludedApp(bundleId: app.bundleId)
                                }) {
                                    Image(systemName: "minus.circle.fill")
                                        .foregroundColor(.red.opacity(0.8))
                                        .font(.system(size: 12))
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 6).fill(Color.secondary.opacity(0.06)))
                        }
                    }
                }

                // Add Custom Excluded App
                HStack(spacing: 6) {
                    TextField("App Display Name", text: $newAppName)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 11))
                    TextField("Bundle ID (e.g. com.app.id)", text: $newAppBundleId)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 11))
                    Button("Add") {
                        let name = newAppName.trimmingCharacters(in: .whitespacesAndNewlines)
                        let bid = newAppBundleId.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !name.isEmpty && !bid.isEmpty {
                            viewModel.addExcludedApp(bundleId: bid, displayName: name)
                            newAppName = ""
                            newAppBundleId = ""
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }

            Divider()

            // Sensitive Content Handling
            VStack(alignment: .leading, spacing: 6) {
                Text("Sensitive Content Protection")
                    .font(.system(size: 13, weight: .bold))

                HStack(spacing: 8) {
                    Image(systemName: "checkmark.shield.fill")
                        .foregroundColor(.green)
                        .font(.system(size: 14))
                    Text("Deterministic Secret Masking Active")
                        .font(.system(size: 12, weight: .medium))
                }

                Text("API keys (OpenAI, AWS, GitHub, Stripe), private keys, and passwords are automatically detected, masked with start/end character hints, and excluded from the SQLite FTS5 search index.")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }
        }
    }

    // MARK: - Storage Tab
    private var storageSettingsView: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Live Storage Metrics Cards
            VStack(alignment: .leading, spacing: 8) {
                Text("Disk & Cache Footprint")
                    .font(.system(size: 13, weight: .bold))

                HStack(spacing: 10) {
                    MetricCardView(
                        title: "Total Stored",
                        value: "\(storageMetrics?.itemCount ?? viewModel.items.count)",
                        subtitle: "\(storageMetrics?.imageCount ?? 0) images"
                    )
                    MetricCardView(
                        title: "Database Size",
                        value: storageMetrics?.databaseSizeFormatted ?? "--",
                        subtitle: "SQLite WAL"
                    )
                    MetricCardView(
                        title: "Blobs Cache",
                        value: storageMetrics?.blobSizeFormatted ?? "--",
                        subtitle: "WebP / JPEG"
                    )
                    MetricCardView(
                        title: "Total Footprint",
                        value: storageMetrics?.totalSizeFormatted ?? "--",
                        subtitle: "Local Only"
                    )
                }
            }

            Divider()

            // Retention Policies
            VStack(alignment: .leading, spacing: 8) {
                Text("Retention & Limits")
                    .font(.system(size: 13, weight: .bold))

                HStack {
                    Text("Auto-Delete unpinned items older than:")
                        .font(.system(size: 12))
                    Spacer()
                    Picker("", selection: $selectedRetentionDays) {
                        Text("7 Days").tag(7)
                        Text("30 Days").tag(30)
                        Text("90 Days").tag(90)
                        Text("Never (Unlimited)").tag(0)
                    }
                    .frame(width: 140)
                }

                HStack {
                    Text("Maximum History Items limit:")
                        .font(.system(size: 12))
                    Spacer()
                    Picker("", selection: $selectedMaxItems) {
                        Text("500 Items").tag(500)
                        Text("1,000 Items").tag(1000)
                        Text("5,000 Items").tag(5000)
                        Text("Unlimited").tag(1000000)
                    }
                    .frame(width: 140)
                }

                Text("📌 Pinned and ⭐ Favorite items are strictly protected and never deleted by retention limits.")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
            }

            Divider()

            // Maintenance Tools
            VStack(alignment: .leading, spacing: 8) {
                Text("Database Maintenance")
                    .font(.system(size: 13, weight: .bold))

                HStack(spacing: 8) {
                    Button("Vacuum & Optimize") {
                        do {
                            try StorageMetricsService.shared.vacuumAndOptimize(database: viewModel.repository.database)
                            loadMetrics()
                            maintenanceMessage = "Database vacuumed & FTS5 optimized!"
                        } catch {
                            maintenanceMessage = "Optimization failed: \(error.localizedDescription)"
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Button("Prune Orphaned Images") {
                        do {
                            let pruned = try StorageMetricsService.shared.pruneOrphanedBlobs(database: viewModel.repository.database)
                            loadMetrics()
                            maintenanceMessage = "Pruned \(pruned) orphaned image files."
                        } catch {
                            maintenanceMessage = "Prune failed: \(error.localizedDescription)"
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Button("Run Retention Purge") {
                        let count = viewModel.runRetentionPurge(retentionDays: selectedRetentionDays, maxItems: selectedMaxItems)
                        loadMetrics()
                        maintenanceMessage = "Purged \(count) expired unpinned items."
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                if let msg = maintenanceMessage {
                    Text(msg)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.green)
                }
            }
        }
    }

    // MARK: - About Tab
    private var aboutSettingsView: some View {
        VStack(spacing: 14) {
            Image(systemName: "doc.on.clipboard.fill")
                .font(.system(size: 40))
                .foregroundColor(.accentColor)

            VStack(spacing: 4) {
                Text("Synapse")
                    .font(.system(size: 18, weight: .bold))
                Text("Version 1.0.0 (Apple Silicon Native)")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
            }

            Text("A production-grade, low-compute, privacy-first smart clipboard manager for macOS.")
                .font(.system(size: 11))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 20)

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: "leaf.fill")
                        .foregroundColor(.green)
                        .font(.system(size: 11))
                    Text("0% idle CPU usage — event-driven & lazy computation")
                        .font(.system(size: 11))
                }
                HStack(spacing: 6) {
                    Image(systemName: "lock.shield.fill")
                        .foregroundColor(.blue)
                        .font(.system(size: 11))
                    Text("100% Local-first — zero network tracking or external analytics")
                        .font(.system(size: 11))
                }
                HStack(spacing: 6) {
                    Image(systemName: "wand.and.stars")
                        .foregroundColor(.purple)
                        .font(.system(size: 11))
                    Text("On-demand AI & OCR — runs exclusively when triggered by user")
                        .font(.system(size: 11))
                }
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.06)))

            Text("Copyright © 2026 Synapse. All rights reserved.")
                .font(.system(size: 10))
                .foregroundColor(.secondary.opacity(0.8))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    private func loadMetrics() {
        storageMetrics = StorageMetricsService.shared.getMetrics(database: viewModel.repository.database)
    }
}

// MARK: - Subviews

public struct MetricCardView: View {
    public let title: String
    public let value: String
    public let subtitle: String

    public var body: some View {
        VStack(spacing: 3) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(.secondary)
            Text(value)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(.primary)
            Text(subtitle)
                .font(.system(size: 9))
                .foregroundColor(.secondary.opacity(0.8))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .padding(.horizontal, 4)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.07)))
    }
}

public struct KeyCapView: View {
    public let symbol: String

    public var body: some View {
        Text(symbol)
            .font(.system(size: 11, weight: .semibold, design: .monospaced))
            .foregroundColor(.primary)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(Color(NSColor.controlBackgroundColor))
                    .shadow(color: Color.black.opacity(0.12), radius: 1, x: 0, y: 1)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 5)
                    .stroke(Color.secondary.opacity(0.2), lineWidth: 0.8)
            )
    }
}

public struct PresetButton: View {
    public let name: String
    public let bundleId: String
    @ObservedObject public var viewModel: ClipboardViewModel

    public var body: some View {
        let isAdded = viewModel.excludedApps.contains { $0.bundleId == bundleId }
        Button(action: {
            if !isAdded {
                viewModel.addExcludedApp(bundleId: bundleId, displayName: name)
            }
        }) {
            HStack(spacing: 3) {
                if isAdded {
                    Image(systemName: "checkmark")
                        .font(.system(size: 8, weight: .bold))
                }
                Text(name)
                    .font(.system(size: 10, weight: .medium))
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Capsule().fill(isAdded ? Color.green.opacity(0.15) : Color.secondary.opacity(0.12)))
            .foregroundColor(isAdded ? .green : .primary)
        }
        .buttonStyle(.plain)
        .disabled(isAdded)
    }
}
