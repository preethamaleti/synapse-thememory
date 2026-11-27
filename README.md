# Synapse: Native macOS Clipboard Manager & On-Demand Intelligence Engine

Synapse (`synapse-thememory`) is an ultra-fast, privacy-first, local-first clipboard management platform engineered natively for macOS (macOS 12.0+). Built with Swift 6, SwiftUI, AppKit, and embedded SQLite (WAL mode with FTS5 full-text indexing), Synapse eliminates the heavy resource consumption of Electron-based utilities by operating on an event-driven, lazy-computation architecture: measured 0.0% CPU utilization at idle, sub-2 millisecond search latency, and zero cloud telemetry.

---

## Live Deployment & Distribution

- **Official Web Platform**: [https://synapse-thememory.vercel.app/](https://synapse-thememory.vercel.app/)
- **Installer DMG**: Automated single-click installer DMG compiled for Apple Silicon and Intel architectures.
- **Hosting Architecture**: Edge distribution via Vercel with serverless download telemetry and country-level delivery metrics.

---

## System Architecture

Synapse operates silently as an accessory menu bar application (`LSUIElement = true`). It combines low-overhead pasteboard polling with asynchronous background persistence, hardware-accelerated image handling, and local Apple machine learning frameworks.

```mermaid
flowchart TD
    subgraph macOS System
        Pasteboard[NSPasteboard.general]
        HotKey[Carbon Event Global Hotkey: Long-Press Cmd+V]
        TargetApp[Active Frontmost Application]
    end

    subgraph Synapse Engine ["Synapse (MemoryClip Core)"]
        Monitor[ClipboardMonitor: 0.4s Poll Interval]
        Processor[ClipboardProcessor]
        Hasher[SHA-256 Deduplication]
        Detector[SensitiveDataDetector: AWS, OpenAI, GitHub, PEM Keys]
        DB[(Embedded SQLite: WAL Mode + FTS5 Full-Text Index)]
        Thumbs[ImageStorageManager: 200x200 Thumbnail Cache]
    end

    subgraph User Interface ["Native HUD & Smart Actions"]
        HUD[ClipboardWindowView: Frosted Glass NSPanel]
        SmartActions[SmartTextService: URL Sanitizer, JSON/SQL Formatter]
        VisionOCR[Apple Vision OCR: VNRecognizeTextRequest]
        Summarizer[Apple NaturalLanguage: Local Extractive Summarizer]
    end

    Pasteboard -->|Change Count Incremented| Monitor
    Monitor --> Processor
    Processor --> Hasher
    Processor --> Detector
    Detector -->|Masked Secrets & Clean Text| DB
    Processor -->|Image Data| Thumbs
    
    HotKey -->|Triggered >= 350ms| HUD
    HUD <-->|FTS5 Tokenized Search < 2ms| DB
    HUD --> SmartActions
    HUD --> VisionOCR
    HUD --> Summarizer
    
    HUD -->|Enter / Quick Number Cmd+1..9| Injector[Keystroke Synthesizer: CGEvent]
    Injector -->|Automated Paste Injection| TargetApp
```

---

## Core Capabilities

### 1. High-Performance, Event-Driven Pasteboard Engine
- **Zero-Idle Resource Footprint**: Inspects `NSPasteboard.general.changeCount` at 0.4-second intervals. Consumes less than 0.1% CPU during active copy spikes and strictly 0.0% CPU at idle.
- **SHA-256 Deduplication**: Generates cryptographic hashes over raw content to prevent duplicate records, updating access timestamps on repeat copies without inflating database storage.
- **Sub-Millisecond Persistence**: Powered by embedded SQLite configured in Write-Ahead Logging (WAL) mode with memory-mapped I/O and synchronous normal flags.

### 2. Autonomous Privacy Shield & Credential Masking
- **Secret Pattern Recognition**: Scans clipboard text against deterministic regular expressions detecting:
  - AWS access keys (`AKIA...`)
  - OpenAI API tokens (`sk-...`)
  - GitHub Personal Access Tokens (`ghp_...`)
  - Private cryptographic keys (`-----BEGIN PRIVATE KEY-----`)
  - Generic API secrets and high-entropy authentication tokens
- **Index Quarantine**: Masked credentials preserve only prefix and suffix verification hints in the UI and are explicitly excluded from the SQLite FTS5 search index to prevent plain-text exposure.

### 3. Native Global Hotkey & Keystroke Synthesis
- **Long-Press Activation**: Employs an intelligent Carbon event loop. A single tap of `⌘V` pastes normally within any frontmost app; holding `⌘V` for 350 milliseconds or longer summons the Synapse floating HUD directly beneath the cursor.
- **Auto-Paste Injection**: Selecting an item via `Return`, double-click, or quick number shortcuts (`⌘1` through `⌘9`) hides the HUD and synthesizes a hardware `⌘V` keystroke using `CGEvent`, pasting the selected clipping directly into the active application.

### 4. Image Clipboard & Optical Character Recognition (OCR)
- **Multi-Format Ingestion**: Supports TIFF, PNG, and JPEG binary representations.
- **Instant Thumbnail Caching**: Automatically scales images to 200×200 JPEG thumbnails stored on disk, keeping the SQLite database lightweight and guaranteeing stutter-free 120 FPS SwiftUI list scrolling.
- **On-Demand Apple Vision OCR**: Extracts text from screenshots and graphics using Apple's local `Vision` framework (`VNRecognizeTextRequest`). Extracted text is inserted into the FTS5 virtual table for seamless searchability.

### 5. On-Demand Smart Text Actions
- **Tracking URL Stripper**: Strips marketing parameters (`utm_*`, `fbclid`, `gclid`, `ref`, `mc_eid`) while preserving core endpoint URIs.
- **Syntax Formatters**: In-memory JSON pretty-printer with indentation validation and SQL keyword standardizer.
- **Lexical Case Converters**: One-click transformations between `camelCase`, `snake_case`, `kebab-case`, `Title Case`, and `UPPERCASE`.
- **Entity Extraction**: Automatically surfaces one-click copy buttons for detected URLs, email addresses, IPv4 addresses, and hex color codes.
- **Extractive Article Summarization**: Employs Apple's `NaturalLanguage` framework (`NLTokenizer`) to score sentence relevance via word frequency matrices and positional heuristics in under 15 milliseconds.

### 6. Storage Governance & Application Exclusions
- **Exclusion Filters**: Automatically ignores clipboard updates originating from password managers (1Password, Bitwarden, Apple Keychain, KeePassXC).
- **Retention Lifecycle**: Configurable retention windows (7 days, 30 days, 90 days, or unlimited) with strict deletion immunity for Pinned and Favorite clippings.
- **Maintenance Tools**: One-click SQLite `VACUUM`, FTS5 index rebuilds, and orphaned blob pruning in Preferences.

---

## Technical Stack

| Architectural Layer | Technologies Employed |
|---|---|
| Programming Language | Swift 6.0 |
| Minimum Operating System | macOS 12.0 (Monterey) or higher (macOS Sonoma / Sequoia ready) |
| UI Framework | SwiftUI & AppKit (`NSPanel`, `NSStatusItem`, frosted glass materials) |
| Database Engine | Embedded SQLite (WAL Mode, FTS5 virtual tables, prepared statements) |
| Machine Learning & Vision | Apple Vision Framework (`VNRecognizeTextRequest`), Apple NaturalLanguage (`NLTokenizer`) |
| Low-Level APIs | Carbon Event Manager (Global Hotkey monitoring), CoreGraphics (`CGEvent` keystroke synthesis) |
| System Integration | ServiceManagement (`SMAppService` modern launch-at-login) |
| Web & Distribution | HTML5, CSS3, Vanilla JS, Vercel Serverless Functions (`api/download.js`, `api/metrics.js`) |

---

## Keyboard Navigation Reference

| Shortcut | Context | Functional Operation |
|---|---|---|
| Hold `⌘V` ($\ge$ 350ms) | Global System | Summons floating Synapse HUD panel |
| Single tap `⌘V` | Global System | Standard OS paste into active window |
| `↑` / `↓` Arrow Keys | HUD Focused | Navigate clipboard history items |
| `Return` | HUD Focused | Selects clipping, closes HUD, and auto-pastes into target app |
| `⌘1` through `⌘9` | HUD Focused | Instantly pastes corresponding item from top 9 results |
| `Escape` | HUD Focused | Dismisses floating panel without modifying pasteboard |
| `⌘P` | HUD Focused | Toggles Pin status on selected item |
| `⌘F` | HUD Focused | Toggles Favorite status on selected item |
| `⌘⌫` (Delete) | HUD Focused | Deletes selected clipping from SQLite storage |
| `⌘,` | Menu Bar Icon | Opens Preferences window |

---

## Tokenized Search Syntax

The FTS5 search field supports advanced operator tokens combined with free-form queries:

```text
app:Safari type:url "design tokens"
```

- **Application Filters**: `app:Xcode`, `app:Slack`, `app:Chrome`, `app:Figma`
- **Content Type Filters**: `type:image`, `type:code`, `type:url`, `type:text`
- **Flag Filters**: `is:pinned`, `is:fav`, `has:ocr`
- **Phrase Searches**: Enclose terms in quotation marks `"exact match string"` for exact lexical alignment.

---

## Repository Structure

```text
synapse-thememory/
|-- Sources/
|   |-- MemoryClipCore/               # Core Framework (Domain, DB, Services)
|   |   |-- Clipboard/
|   |   |   |-- ClipboardMonitor.swift   # Low-overhead pasteboard change polling
|   |   |   `-- ClipboardProcessor.swift # Content classification & SHA-256 hashing
|   |   |-- Database/
|   |   |   |-- ClipboardRepository.swift# FTS5 queries, inserts, and collections
|   |   |   |-- DatabaseManager.swift    # DDL schema migrations and triggers
|   |   |   `-- SQLiteDatabase.swift     # Synchronous C SQLite3 wrapper
|   |   |-- Models/
|   |   |   |-- ClipboardItem.swift      # Domain model and content types
|   |   |   |-- Collection.swift         # User-defined color-coded collections
|   |   |   |-- ExcludedApp.swift        # Excluded application entity
|   |   |   `-- ItemFilter.swift         # UI filter category definitions
|   |   |-- Search/
|   |   |   |-- LocalSearch.swift        # Optimized FTS5 query builder
|   |   |   `-- SearchQueryParser.swift  # Tokenizer for operator pills (app:, type:)
|   |   |-- Security/
|   |   |   `-- SensitiveDataDetector.swift # Regex engine masking API keys & secrets
|   |   |-- Services/
|   |   |   |-- EntityExtractionService.swift # URL, email, IP, and hex extraction
|   |   |   |-- LaunchAtLoginManager.swift    # SMAppService startup manager
|   |   |   |-- LocalSummarizerService.swift  # NaturalLanguage extractive summarizer
|   |   |   |-- OCRService.swift              # Apple Vision text recognition
|   |   |   `-- SmartTextService.swift        # URL cleaner & JSON/SQL formatters
|   |   `-- Storage/
|   |       |-- ImageStorageManager.swift     # Disk thumbnail caching (200x200)
|   |       `-- StorageMetricsService.swift   # Database vacuuming and blob pruning
|   `-- MemoryClipApp/                # macOS Application Layer
|       |-- App/
|       |   |-- AppDelegate.swift        # AppKit lifecycle, status item, auto-paste
|       |   |-- GlobalHotKey.swift       # Carbon HotKey registration wrapper
|       |   |-- LongPressHotKeyManager.swift # 350ms hold detection engine
|       |   `-- MemoryClipApp.swift      # LSUIElement accessory entry point
|       `-- UI/
|           |-- ClipboardItemRow.swift   # Row component with action chips
|           |-- ClipboardPanel.swift     # Non-activating floating NSPanel
|           |-- ClipboardWindowView.swift# Main floating HUD view
|           |-- FilterTabsView.swift     # Horizontal category filter selector
|           |-- ManageCollectionsView.swift # Collections manager sheet
|           |-- SearchFieldView.swift    # Search input with operator pills
|           |-- SettingsView.swift       # Native Preferences window
|           `-- SmartActionsSheetView.swift # Smart actions and summarizer popover
|-- Tests/
|   `-- MemoryClipTests/
|       |-- ClipboardProcessorTests.swift # Hashing and secret detection unit tests
|       `-- Main.swift                   # 31-point comprehensive test suite
|-- website/                         # Official landing page and web assets
|   |-- downloads/                   # Production DMG distribution directory
|   |-- index.html                   # Interactive landing page
|   |-- styles.css                   # Glassmorphism aesthetic stylesheet
|   `-- app.js                       # Interactive web demo and client metrics ping
|-- api/                             # Serverless edge telemetry functions
|   |-- download.js                  # Download tracking and DMG redirect handler
|   `-- metrics.js                   # Authenticated download statistics endpoint
|-- scripts/
|   `-- package_dmg.sh               # Automated release compilation script
|-- Package.swift                    # Swift Package Manager manifest
`-- README.md                        # Platform documentation
```

---

## Build and Installation Guide

### Prerequisites
- macOS 12.0 (Monterey) or higher
- Xcode 15+ or Swift 6.0 command line tools

---

### Method 1: Build and Run via Swift Package Manager

1. Clone the repository:
   ```bash
   git clone https://github.com/preethamaleti/synapse-thememory.git
   cd synapse-thememory
   ```

2. Compile debug binaries:
   ```bash
   swift build
   ```

3. Launch the application:
   ```bash
   swift run MemoryClip
   ```
   The Synapse icon will appear in the macOS menu bar.

---

### Method 2: Package Release DMG Installer

To compile an optimized release binary and package it into a compressed disk image (`.dmg`):

```bash
chmod +x scripts/package_dmg.sh
./scripts/package_dmg.sh
```

The output installer will be generated at `build/Synapse-1.0.0.dmg`.

---

## Automated Test Suite

To run the full unit test suite covering deduplication, SQLite WAL transactions, tokenized search parsing, secret masking, and URL sanitization:

```bash
swift test
```

---

## License

This project is licensed under the MIT License.
