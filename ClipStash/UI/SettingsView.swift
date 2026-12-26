import SwiftUI
import ServiceManagement
import AppKit

/// Settings view with detailed, organized tabs
struct SettingsView: View {
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var historyShortcut: HistoryShortcut
    @State private var newBundleId = ""
    @State private var diagnostics: Diagnostics?
    @State private var showResetConfirmation = false
    
    struct Diagnostics {
        let itemCount: Int
        let pinnedCount: Int
        let dbSize: Int64
        let imagesSize: Int64
        let fts5Available: Bool
        let isMonitoring: Bool
    }
    
    var body: some View {
        TabView {
            generalTab
                .tabItem {
                    Label("General", systemImage: "gear")
                }
            
            captureTab
                .tabItem {
                    Label("Capture", systemImage: "arrow.down.doc")
                }
            
            limitsTab
                .tabItem {
                    Label("Storage", systemImage: "externaldrive")
                }
            
            privacyTab
                .tabItem {
                    Label("Privacy", systemImage: "hand.raised")
                }
            
            exportTab
                .tabItem {
                    Label("Export", systemImage: "square.and.arrow.up")
                }
            
            diagnosticsTab
                .tabItem {
                    Label("Advanced", systemImage: "wrench.and.screwdriver")
                }
            
            aboutTab
                .tabItem {
                    Label("About", systemImage: "info.circle")
                }
        }
        .padding()
        .frame(width: 620, height: 460)
    }
    
    // MARK: - General Tab
    
    private var generalTab: some View {
        Form {
            Section {
                GroupBox {
                    VStack(alignment: .leading, spacing: 12) {
                        Toggle(isOn: $settings.launchAtLogin) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Launch at Login")
                                    .font(.body)
                                Text("Start ClipStash automatically when you log in")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        .onChange(of: settings.launchAtLogin) { oldValue, newValue in
                            updateLaunchAtLogin(enabled: newValue)
                        }
                        
                        Divider()
                        
                        Toggle(isOn: Binding(
                            get: { historyShortcut.isEnabled },
                            set: historyShortcut.setEnabled
                        )) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Quick History")
                                Text(historyShortcut.unavailable
                                     ? String(localized: "⌃⌥⌘V is unavailable. Check other shortcuts and try again.")
                                     : String(localized: "Press ⌃⌥⌘V in any app to search your clipboard."))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .accessibilityLabel("Quick History")
                        .accessibilityHint(historyShortcut.unavailable
                            ? String(localized: "Shortcut unavailable. Check other shortcuts and try again.")
                            : String(localized: "Use Control Option Command V to open clipboard history."))
                    }
                    .padding(8)
                }
                
                HStack {
                    Image(systemName: "info.circle")
                        .foregroundStyle(Color.accentColor)
                    Text("Move app to /Applications for Launch at Login to work reliably.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(.top, 4)
            }
        }
        .padding()
    }
    
    // MARK: - Capture Tab
    
    private var captureTab: some View {
        Form {
            Section {
                GroupBox(label: Label("Content Types", systemImage: "doc.on.doc")) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Image(systemName: "doc.text")
                                .foregroundStyle(Color.accentColor)
                                .frame(width: 20)
                            Text("Text")
                            Spacer()
                            Text("Always captured")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        Divider()
                        
                        Toggle(isOn: $settings.saveImages) {
                            HStack {
                                Image(systemName: "photo")
                                    .foregroundStyle(.secondary)
                                    .frame(width: 20)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Images")
                                    Text("Capture screenshots and copied images")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                    }
                    .padding(8)
                }
                
                GroupBox(label: Label("Processing", systemImage: "wand.and.stars")) {
                    VStack(alignment: .leading, spacing: 12) {
                        Toggle(isOn: $settings.dedupEnabled) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Skip Duplicates")
                                Text("Don't save identical content twice")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        
                        Divider()
                        
                        Toggle(isOn: $settings.bytePreserveMode) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Preserve Whitespace")
                                Text("Keep exact spaces, tabs, and newlines")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    .padding(8)
                }
            }
        }
        .padding()
    }
    
    // MARK: - Limits Tab
    
    private var limitsTab: some View {
        Form {
            Section {
                GroupBox(label: Label("History Size", systemImage: "clock.arrow.circlepath")) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Maximum Items")
                            Spacer()
                            Text(settings.historyLimit, format: .number)
                                .font(.headline)
                                .foregroundStyle(Color.accentColor)
                        }
                        
                        Slider(value: Binding(
                            get: { Double(settings.historyLimit) },
                            set: { settings.historyLimit = Int($0) }
                        ), in: 100...2000, step: 100)
                        .accessibilityLabel("Maximum Items")
                        .accessibilityValue(settings.historyLimit.formatted())
                        
                        HStack {
                            Text(100, format: .number)
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Spacer()
                            Text(2000, format: .number)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(8)
                }
                
                GroupBox(label: Label("Size Limits", systemImage: "arrow.up.arrow.down")) {
                    VStack(alignment: .leading, spacing: 16) {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Image(systemName: "doc.text")
                                    .foregroundStyle(Color.accentColor)
                                Text("Text")
                                Spacer()
                                Text(ByteCountFormatter.string(fromByteCount: Int64(settings.textMaxBytes), countStyle: .binary))
                                    .font(.headline)
                                    .foregroundStyle(Color.accentColor)
                            }
                            
                            Slider(value: Binding(
                                get: { Double(settings.textMaxBytes) },
                                set: { settings.textMaxBytes = Int($0) }
                            ), in: 10_000...1_000_000, step: 10_000)
                            .accessibilityLabel("Maximum text size")
                            .accessibilityValue(ByteCountFormatter.string(fromByteCount: Int64(settings.textMaxBytes), countStyle: .binary))
                        }
                        
                        Divider()
                        
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Image(systemName: "photo")
                                    .foregroundStyle(.secondary)
                                Text("Image")
                                Spacer()
                                Text(ByteCountFormatter.string(fromByteCount: Int64(settings.imageMaxBytes), countStyle: .binary))
                                    .font(.headline)
                                    .foregroundStyle(.secondary)
                            }
                            
                            Slider(value: Binding(
                                get: { Double(settings.imageMaxBytes) },
                                set: { settings.imageMaxBytes = Int($0) }
                            ), in: 1_000_000...20_000_000, step: 1_000_000)
                            .accessibilityLabel("Maximum image size")
                            .accessibilityValue(ByteCountFormatter.string(fromByteCount: Int64(settings.imageMaxBytes), countStyle: .binary))
                        }
                    }
                    .padding(8)
                }
            }
        }
        .padding()
    }
    
    // MARK: - Privacy Tab
    
    private var privacyTab: some View {
        Form {
            Section {
                GroupBox(label: Label("Automatic Protection", systemImage: "shield.checkered")) {
                    VStack(alignment: .leading, spacing: 12) {
                        Toggle(isOn: $settings.ignoreConcealed) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Ignore Password Managers")
                                    .font(.body)
                                Text("Skip clipboard items marked as concealed (1Password, etc.)")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        
                        Divider()
                        
                        Toggle(isOn: $settings.ignoreTransient) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Ignore Transient Items")
                                    .font(.body)
                                Text("Skip temporary clipboard content")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    .padding(8)
                }
                
                GroupBox(label: Label("Ignored Apps", systemImage: "app.badge.checkmark")) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Clipboard from these apps will not be captured")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        HStack {
                            TextField(String("com.example.app"), text: $newBundleId)
                                .accessibilityLabel("App bundle identifier")
                                .textFieldStyle(.roundedBorder)
                                .font(.system(.body, design: .monospaced))
                            
                            Button {
                                if !newBundleId.isEmpty {
                                    settings.addIgnoredBundleId(newBundleId)
                                    newBundleId = ""
                                }
                            } label: {
                                Image(systemName: "plus.circle.fill")
                                    .foregroundStyle(Color.accentColor)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Add to Ignore List")
                            .disabled(newBundleId.isEmpty)
                            
                            Button {
                                selectAppFromFinder()
                            } label: {
                                Image(systemName: "folder")
                                    .foregroundStyle(Color.accentColor)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Choose app from Finder")
                            .help("Choose app from Finder")
                        }
                        
                        if !settings.ignoredBundleIds.isEmpty {
                            ScrollView {
                                VStack(spacing: 4) {
                                    ForEach(settings.ignoredBundleIds, id: \.self) { bundleId in
                                        HStack {
                                            if let appName = appName(for: bundleId) {
                                                Text(appName)
                                                    .font(.caption)
                                                    .foregroundColor(.primary)
                                                Text(verbatim: "(\(bundleId))")
                                                    .font(.system(.caption2, design: .monospaced))
                                                    .foregroundColor(.secondary)
                                            } else {
                                                Text(bundleId)
                                                    .font(.system(.caption, design: .monospaced))
                                            }
                                            Spacer()
                                            Button {
                                                settings.removeIgnoredBundleId(bundleId)
                                            } label: {
                                                Image(systemName: "xmark.circle")
                                                    .accessibilityLabel("Remove \(bundleId) from Ignore List")
                                                    .foregroundColor(.red.opacity(0.7))
                                            }
                                            .buttonStyle(.plain)
                                        }
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(Color(NSColor.controlBackgroundColor))
                                        .cornerRadius(4)
                                    }
                                }
                            }
                            .frame(maxHeight: 100)
                        }
                    }
                    .padding(8)
                }
            }
        }
        .padding()
    }
    
    private func selectAppFromFinder() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.message = String(localized: "Select an application to ignore")
        panel.prompt = String(localized: "Add to Ignore List")
        
        if panel.runModal() == .OK, let url = panel.url {
            if let bundle = Bundle(url: url), let bundleId = bundle.bundleIdentifier {
                settings.addIgnoredBundleId(bundleId)
            }
        }
    }
    
    private func appName(for bundleId: String) -> String? {
        // Try to find app name from common locations
        let paths = ["/Applications", "/System/Applications", "/Applications/Utilities"]
        for basePath in paths {
            if let apps = try? FileManager.default.contentsOfDirectory(atPath: basePath) {
                for app in apps where app.hasSuffix(".app") {
                    let appPath = "\(basePath)/\(app)"
                    if let bundle = Bundle(path: appPath), bundle.bundleIdentifier == bundleId {
                        return bundle.infoDictionary?["CFBundleName"] as? String ?? app.replacingOccurrences(of: ".app", with: "")
                    }
                }
            }
        }
        return nil
    }
    
    // MARK: - Export Tab
    
    @State private var exportScope: ExportScopeOption = .last100
    @State private var exportFormat: ExportFormatOption = .markdown
    @State private var includeImages = false
    @State private var isExporting = false
    @State private var exportResult: ExportService.ExportResult?
    @State private var exportError: String?
    @State private var availableApps: [String] = []
    @State private var selectedApps: Set<String> = []
    @State private var useAppFilter = false
    
    enum ExportScopeOption: String, CaseIterable {
        case last50 = "Last 50"
        case last100 = "Last 100"
        case last200 = "Last 200"
        case last500 = "Last 500"
        case today = "Today"
        case pinnedOnly = "Pinned Only"
        case fromApps = "Selected Apps"
        
        var scope: ExportService.ExportScope {
            switch self {
            case .last50: return .lastN(50)
            case .last100: return .lastN(100)
            case .last200: return .lastN(200)
            case .last500: return .lastN(500)
            case .today: return .today
            case .pinnedOnly: return .pinnedOnly
            case .fromApps: return .lastN(100) // Will be overridden
            }
        }
    }
    
    enum ExportFormatOption: String, CaseIterable {
        case markdown = "Markdown"
        case plainText = "Plain Text"
        
        var format: ExportService.ExportFormat {
            switch self {
            case .markdown: return .markdown
            case .plainText: return .plainText
            }
        }
    }
    
    private var exportTab: some View {
        VStack(spacing: 16) {
            if let result = exportResult {
                // Success state
                VStack(spacing: 12) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 36))
                        .foregroundColor(.green)
                    
                    Text("Items exported: \(result.itemCount)")
                        .font(.headline)
                    
                    Text("Files: \(result.files.count) · Ready for NotebookLM")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    VStack(spacing: 8) {
                        HStack(spacing: 12) {
                            Button("Reveal in Finder") {
                                if let first = result.files.first {
                                    NSWorkspace.shared.selectFile(first.path, inFileViewerRootedAtPath: "")
                                }
                            }
                            .buttonStyle(.bordered)
                            
                            Button {
                                if let url = URL(string: "https://notebooklm.google.com") {
                                    NSWorkspace.shared.open(url)
                                }
                            } label: {
                                Label("Open NotebookLM", systemImage: "brain")
                            }
                            .buttonStyle(.borderedProminent)
                        }
                        
                        Button("New Export") {
                            exportResult = nil
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                    
                    Text("Drag exported .md files into a NotebookLM notebook")
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            } else {
                // Options
                VStack(spacing: 12) {
                    // Scope
                    HStack {
                        Text("What to export")
                        Spacer()
                        Picker("What to export", selection: $exportScope) {
                            ForEach(ExportScopeOption.allCases, id: \.self) { opt in
                                Text(LocalizedStringKey(opt.rawValue)).tag(opt)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .frame(width: 200)
                    }
                    
                    // App checkboxes when "Selected Apps" chosen
                    if exportScope == .fromApps {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Select apps:")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            
                            if availableApps.isEmpty {
                                Text("No apps in history")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .italic()
                            } else {
                                ScrollView {
                                    VStack(alignment: .leading, spacing: 4) {
                                        ForEach(availableApps, id: \.self) { app in
                                            Toggle(isOn: Binding(
                                                get: { selectedApps.contains(app) },
                                                set: { isOn in
                                                    if isOn { selectedApps.insert(app) }
                                                    else { selectedApps.remove(app) }
                                                }
                                            )) {
                                                Text(appName(for: app) ?? app)
                                                    .font(.caption)
                                            }
                                            .toggleStyle(.checkbox)
                                        }
                                    }
                                }
                                .frame(maxHeight: 80)
                            }
                        }
                        .padding(8)
                        .background(Color(NSColor.controlBackgroundColor))
                        .cornerRadius(6)
                    }
                    
                    // Format
                    HStack {
                        Text("Format")
                        Spacer()
                        Picker("Format", selection: $exportFormat) {
                            ForEach(ExportFormatOption.allCases, id: \.self) { opt in
                                Text(LocalizedStringKey(opt.rawValue)).tag(opt)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.segmented)
                        .frame(width: 205)
                    }
                    
                    // Options
                    Toggle("Include image references", isOn: $includeImages)
                    
                    if let error = exportError {
                        Text(error)
                            .font(.caption)
                            .foregroundColor(.red)
                    }
                    
                    // Export button
                    Button {
                        Task { await performExport() }
                    } label: {
                        if isExporting {
                            ProgressView()
                                .scaleEffect(0.8)
                        } else {
                            Label("Export Now", systemImage: "square.and.arrow.up")
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(isExporting || (exportScope == .fromApps && selectedApps.isEmpty))
                    
                    // Info about NotebookLM
                    Text("Auto-splits at ~400K words (NotebookLM limit: 500K)")
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: 370)
            }
            
            Spacer()
        }
        .padding()
        .onAppear {
            Task {
                availableApps = (try? await StorageManager.shared.getUniqueApps()) ?? []
            }
        }
    }
    
    private func performExport() async {
        isExporting = true
        exportError = nil

        guard let selectedDirectory = ExportDestinationPicker.chooseDirectory() else {
            isExporting = false
            return
        }
        let destinationDir = ExportDestinationPicker.uniqueExportDirectory(inside: selectedDirectory)

        let hasScopedAccess = selectedDirectory.startAccessingSecurityScopedResource()
        defer {
            if hasScopedAccess {
                selectedDirectory.stopAccessingSecurityScopedResource()
            }
        }
        
        do {
            let scope: ExportService.ExportScope
            if exportScope == .fromApps {
                scope = .fromApps(Array(selectedApps))
            } else {
                scope = exportScope.scope
            }
            
            exportResult = try await ExportService.shared.exportNewFolder(
                scope: scope,
                format: exportFormat.format,
                includeImageRefs: includeImages,
                destinationDir: destinationDir
            )
        } catch {
            exportError = ExportDestinationPicker.presentationError(error).localizedDescription
        }
        
        isExporting = false
    }
    
    // MARK: - Diagnostics Tab
    
    private var diagnosticsTab: some View {
        Form {
            Section {
                GroupBox(label: Label("Status", systemImage: "heart.text.square")) {
                    VStack(spacing: 8) {
                        if let diag = diagnostics {
                            StatusRow(icon: "doc.on.doc", label: "Total Items", value: diag.itemCount.formatted())
                            StatusRow(icon: "pin", label: "Pinned", value: diag.pinnedCount.formatted())
                            StatusRow(icon: "externaldrive", label: "Database", value: ByteCountFormatter.string(fromByteCount: Int64(diag.dbSize), countStyle: .binary))
                            StatusRow(icon: "photo.stack", label: "Images", value: ByteCountFormatter.string(fromByteCount: Int64(diag.imagesSize), countStyle: .binary))
                        } else {
                            ProgressView()
                                .frame(maxWidth: .infinity, alignment: .center)
                        }
                    }
                    .padding(8)
                }
                
                HStack {
                    Button {
                        Task { await loadDiagnostics() }
                    } label: {
                        Label("Refresh", systemImage: "arrow.clockwise")
                    }
                    
                    Spacer()
                    
                    Button(role: .destructive) {
                        showResetConfirmation = true
                    } label: {
                        Label("Clear All History", systemImage: "trash")
                    }
                }
                .padding(.top, 8)
            }
        }
        .padding()
        .onAppear {
            Task { await loadDiagnostics() }
        }
        .confirmationDialog("Clear All History?", isPresented: $showResetConfirmation) {
            Button("Clear All", role: .destructive) {
                Task {
                    try? await StorageManager.shared.clearAll(keepPinned: false)
                    await loadDiagnostics()
                }
            }
            Button("Keep Pinned Items") {
                Task {
                    try? await StorageManager.shared.clearAll(keepPinned: true)
                    await loadDiagnostics()
                }
            }
            Button("Cancel", role: .cancel) {}
        }
    }
    
    // MARK: - Helpers
    
    private func loadDiagnostics() async {
        let itemCount = (try? await StorageManager.shared.count()) ?? 0
        let pinnedCount = itemCount - ((try? await StorageManager.shared.countUnpinned()) ?? 0)
        let dbSize = await StorageManager.shared.getDatabaseSize()
        let imagesSize = await StorageManager.shared.getImagesFolderSize()
        let fts5Available = await StorageManager.shared.isFTS5Available
        let isMonitoring = await MainActor.run { ClipboardMonitor.shared.isRunning }
        
        await MainActor.run {
            diagnostics = Diagnostics(
                itemCount: itemCount,
                pinnedCount: pinnedCount,
                dbSize: dbSize,
                imagesSize: imagesSize,
                fts5Available: fts5Available,
                isMonitoring: isMonitoring
            )
        }
    }
    
    private func updateLaunchAtLogin(enabled: Bool) {
        if #available(macOS 13.0, *) {
            do {
                if enabled {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
            } catch {
                print("Failed to update launch at login: \(error)")
            }
        }
    }
    
}

@MainActor
enum ExportDestinationPicker {
    static func presentationError(_ error: Error) -> NSError {
        guard let failure = error as? ExportError else { return error as NSError }
        let description: String
        switch failure {
        case .noItemsToExport:
            description = String(localized: "No items to export")
        case .selectionChanged:
            description = String(localized: "Some selected clips are no longer in history. Select the clips again.")
        case .writeError:
            description = String(localized: "Could not finish writing the export. Check the destination folder and the selected images.")
        }
        let original = error as NSError
        return NSError(domain: original.domain, code: original.code, userInfo: [
            NSLocalizedDescriptionKey: description,
            NSUnderlyingErrorKey: original
        ])
    }

    static func chooseDirectory() -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
        panel.message = String(localized: "Choose where ClipStash will save the export files.")
        panel.prompt = String(localized: "Choose Export Folder")

        guard panel.runModal() == .OK else {
            return nil
        }

        return panel.url
    }

    static func uniqueExportDirectory(inside parent: URL, date: Date = Date(), id: UUID = UUID()) -> URL {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        let timestamp = formatter.string(from: date)
        let shortID = String(id.uuidString.prefix(8))
        return parent.appendingPathComponent("ClipStash_Export_\(timestamp)_\(shortID)", isDirectory: true)
    }
}

// MARK: - Status Row Component

struct StatusRow: View {
    let icon: String
    let label: LocalizedStringKey
    let value: String
    var valueColor: Color = .primary
    
    var body: some View {
        HStack {
            Image(systemName: icon)
                .frame(width: 16)
                .foregroundColor(.secondary)
            Text(label)
                .font(.caption)
            Spacer()
            Text(value)
                .font(.caption.bold())
                .foregroundColor(valueColor)
        }
    }
}

// MARK: - About Tab

extension SettingsView {
    private var displayName: String {
        let bundle = Bundle.main
        return (bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
            ?? (bundle.object(forInfoDictionaryKey: "CFBundleName") as? String)
            ?? ProcessInfo.processInfo.processName
    }

    private var aboutTab: some View {
        VStack(spacing: 16) {
            Spacer()
            
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable()
                .scaledToFit()
                .frame(width: 80, height: 80)
                .accessibilityHidden(true)

            Text(displayName)
                .font(.title.bold())

            if let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
               !version.isEmpty {
                Text("Version \(version)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 8) {
                Button {
                    if let url = URL(string: "https://kikuai.dev") {
                        NSWorkspace.shared.open(url)
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text("Made by KikuAI Lab")
                        Image(systemName: "arrow.up.right.square")
                            .font(.caption)
                    }
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.accentColor)
                
                Button {
                    if let url = URL(string: "https://github.com/KikuAI-Lab/ClipStash") {
                        NSWorkspace.shared.open(url)
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left.forwardslash.chevron.right")
                            .font(.caption)
                        Text("View on GitHub")
                    }
                }
                .buttonStyle(.plain)
                .foregroundColor(.secondary)
            }
            
            Divider()
                .frame(width: 200)
            
            VStack(spacing: 8) {
                Text("Support Development")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                HStack(spacing: 8) {
                    SupportButton(title: "Gumroad", url: "https://kiku0.gumroad.com/coffee")
                    SupportButton(title: "BMC", url: "https://buymeacoffee.com/kiku")
                    SupportButton(title: "Thanks", url: "https://thanks.dev/d/gh/kiku-jw")
                    SupportButton(title: "Ko-fi", url: "https://ko-fi.com/kiku_jw")
                }
            }
            
            Spacer()
        }
    }
}

struct SupportButton: View {
    let title: String
    let url: String
    
    var body: some View {
        Button {
            if let buttonUrl = URL(string: url) {
                NSWorkspace.shared.open(buttonUrl)
            }
        } label: {
            Text(title)
                .font(.caption)
                .fontWeight(.medium)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(6)
        .help(url)
    }
}

#Preview {
    SettingsView()
        .environmentObject(AppSettings.shared)
        .environmentObject(HistoryShortcut(install: { _ in nil }, show: {}))
}
