import SwiftUI
import Combine

/// Filter for clipboard content types
enum ClipFilter: String, CaseIterable {
    case all = "All"
    case text = "Text"
    case images = "Images"
}

/// Main popover view showing clipboard history
struct PopoverView: View {
    @EnvironmentObject var viewModel: ClipboardViewModel
    @EnvironmentObject var settings: AppSettings
    
    @State private var showClearConfirmation = false
    @State private var hoveredItemId: Int64?
    @State private var availableApps: [String] = []
    @State private var searchTask: Task<Void, Never>?
    @State private var exportSelection: Set<Int64>?
    @State private var isExportingSelection = false
    @FocusState private var isSearchFocused: Bool
    @State private var quickCopyFailed = false
    var dismissHistory: (() -> Void)? = nil
    
    var body: some View {
        VStack(spacing: 0) {
            // Header with search and filter
            headerView
            
            Divider()
            
            // Items list
            if viewModel.filteredItems.isEmpty && !viewModel.isLoading {
                emptyState
            } else {
                itemsList
            }
            
            // Loading indicator
            if viewModel.isLoading {
                ProgressView()
                    .scaleEffect(0.7)
                    .padding(.vertical, 4)
            }
            if let exportSelection {
                selectionBar(count: exportSelection.count)
            } else if let dismissHistory {
                Divider()
                quickActions(close: dismissHistory)
            }
        }
        .frame(width: 400, height: 480)
        .background(Color(NSColor.windowBackgroundColor))
        .onAppear {
            if dismissHistory != nil { isSearchFocused = true }
            Task {
                await viewModel.loadInitial()
                await loadAvailableApps()
            }
        }
        .onChange(of: dismissHistory == nil ? nil : viewModel.quickResult?.id, initial: true) { _, id in
            // Give Return a visible target before the first arrow-key press.
            quickCopyFailed = false
            if dismissHistory != nil, exportSelection == nil, let id, viewModel.selectedItemId != id {
                viewModel.selectedItemId = id
            }
        }
        // SwiftUI can deliver key presses during a layout pass. Enqueue navigation and
        // Return on the same serial queue so a fast Down + Return keeps its order.
        .onKeyPress(.upArrow) {
            guard exportSelection == nil else { return .ignored }
            DispatchQueue.main.async { viewModel.selectPrevious() }
            return .handled
        }
        .onKeyPress(.downArrow) {
            guard exportSelection == nil else { return .ignored }
            DispatchQueue.main.async { viewModel.selectNext() }
            return .handled
        }
        .onKeyPress(.return) {
            guard exportSelection == nil else { return .ignored }
            DispatchQueue.main.async { copyFromKeyboard() }
            return .handled
        }
        .onKeyPress(.escape) {
            if exportSelection != nil {
                guard !isExportingSelection else { return .ignored }
                exportSelection = nil
                return .handled
            }
            if let dismissHistory {
                dismissHistory()
                return .handled
            }
            if !viewModel.searchQuery.isEmpty {
                viewModel.searchQuery = ""
                return .handled
            }
            return .ignored
        }
        .onKeyPress(characters: CharacterSet(charactersIn: "fFpP"), phases: .down) { press in
            guard press.modifiers == .command, exportSelection == nil else { return .ignored }
            if press.characters.lowercased() == "f" {
                isSearchFocused = true
                return .handled
            }
            guard press.characters.lowercased() == "p", let item = viewModel.selectedItem else { return .ignored }
            Task { await viewModel.togglePinned(item) }
            return .handled
        }
        .onKeyPress(.delete) {
            guard dismissHistory == nil, exportSelection == nil, !isSearchFocused,
                  let item = viewModel.selectedItem else { return .ignored }
            Task { await viewModel.deleteItem(item) }
            return .handled
        }
        .alert("Clear History", isPresented: $showClearConfirmation) {
            Button("Clear All", role: .destructive) {
                Task { await viewModel.clearHistory(keepPinned: false) }
            }
            Button("Keep Pinned") {
                Task { await viewModel.clearHistory(keepPinned: true) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This action cannot be undone.")
        }
    }

    private func quickActions(close: @escaping () -> Void) -> some View {
        HStack(spacing: 16) {
            if quickCopyFailed {
                Text("Couldn’t copy this clip.")
            } else if viewModel.quickResult != nil {
                Label("Choose", systemImage: "arrow.up.arrow.down")
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if viewModel.quickResult != nil {
                Button(action: copyFromKeyboard) {
                    Label("Copy", systemImage: "return")
                }
            }
            Button(action: close) {
                Label("Close", systemImage: "escape")
            }
            .keyboardShortcut(.cancelAction)
        }
        .buttonStyle(.plain)
        .font(.caption)
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
    }

    private func copyFromKeyboard() {
        guard let dismissHistory else {
            viewModel.copySelected()
            return
        }
        guard viewModel.quickResult != nil else { return }
        viewModel.copyQuickResult { copied in
            if copied { dismissHistory() } else { quickCopyFailed = true }
        }
    }

    private func selectionBar(count: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Divider()
            Text("The export may contain sensitive data.")
                .fixedSize(horizontal: false, vertical: true)
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack {
                Button("Cancel") { exportSelection = nil }
                    .disabled(isExportingSelection)
                Spacer()
                Button("Export Selected (\(count))…", action: exportChosenClips)
                    .buttonStyle(.borderedProminent)
                    .disabled(count == 0 || isExportingSelection)
            }
        }
        .padding(10)
    }

    private func exportChosenClips() {
        guard let ids = exportSelection, !ids.isEmpty, !isExportingSelection else { return }
        isExportingSelection = true
        guard let directory = ExportDestinationPicker.chooseDirectory() else {
            isExportingSelection = false
            return
        }
        Task {
            defer { isExportingSelection = false }
            do {
                let result = try await viewModel.exportSelected(ids, to: directory)
                exportSelection = nil
                if let firstFile = result.files.first {
                    NSWorkspace.shared.activateFileViewerSelecting([firstFile])
                }
            } catch {
                NSApp.presentError(ExportDestinationPicker.presentationError(error))
            }
        }
    }
    
    private func loadAvailableApps() async {
        do {
            availableApps = try await viewModel.availableApps()
        } catch {
            availableApps = []
        }
    }
    
    private func triggerSearch() {
        searchTask?.cancel()
        searchTask = Task {
            try? await Task.sleep(nanoseconds: 150_000_000) // 150ms debounce
            guard !Task.isCancelled else { return }
            await viewModel.search()
        }
    }
    
    // MARK: - Header
    
    private var headerView: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)

                    TextField("Search clipboard...", text: $viewModel.searchQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13))
                        .focused($isSearchFocused)
                        .help("Search clipboard history (⌘F)")
                        .onSubmit {
                            if dismissHistory != nil, exportSelection == nil {
                                DispatchQueue.main.async { copyFromKeyboard() }
                            }
                        }
                        .onChange(of: viewModel.searchQuery) { _, _ in
                            triggerSearch()
                        }

                    if !viewModel.searchQuery.isEmpty {
                        Button {
                            viewModel.searchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Clear search")
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Color(NSColor.controlBackgroundColor))
                .cornerRadius(8)
                .disabled(exportSelection != nil)

                if dismissHistory == nil {
                    Button {
                        isSearchFocused = false
                        exportSelection = []
                    } label: {
                        Image(systemName: "checklist")
                            .frame(width: 22, height: 22)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Select Clips for Export")
                    .help("Select clips for export")
                    .buttonStyle(.plain)
                    .disabled(exportSelection != nil || viewModel.filteredItems.isEmpty || viewModel.isLoading)

                    // Clear button
                    Button {
                        showClearConfirmation = true
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 11))
                            .frame(width: 22, height: 22)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundColor(.red.opacity(0.8))
                    .accessibilityLabel("Clear History")
                    .help("Clear History")
                    .disabled(exportSelection != nil)
                }
            }

            // Filter row
            HStack(spacing: 8) {
                // Type filter
                Picker("Clip type", selection: $viewModel.selectedFilter) {
                    ForEach(ClipFilter.allCases, id: \.self) { filter in
                        Text(LocalizedStringKey(filter.rawValue)).tag(filter)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(maxWidth: .infinity, alignment: .leading)
                .disabled(exportSelection != nil)

                // App filter
                Menu {
                    Button("All Apps") {
                        viewModel.selectedApp = "all"
                    }
                    if !availableApps.isEmpty {
                        Divider()
                        ForEach(availableApps, id: \.self) { app in
                            Button(appDisplayName(for: app)) {
                                viewModel.selectedApp = app
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "app.badge")
                            .font(.system(size: 10))
                        Text(viewModel.selectedApp == "all" ? String(localized: "Apps") : appDisplayName(for: viewModel.selectedApp))
                            .font(.system(size: 11))
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .frame(maxWidth: 128)
                    .background(viewModel.selectedApp != "all" ? Color.accentColor.opacity(0.15) : Color(NSColor.controlBackgroundColor))
                    .cornerRadius(6)
                }
                .buttonStyle(.plain)
                .frame(width: 128)
                .help(viewModel.selectedApp == "all" ? String(localized: "All Apps") : appDisplayName(for: viewModel.selectedApp))
                .disabled(exportSelection != nil)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }
    
    private func appDisplayName(for bundleId: String) -> String {
        let components = bundleId.split(separator: ".")
        if let last = components.last {
            let name = String(last)
            return name.prefix(1).uppercased() + name.dropFirst()
        }
        return bundleId
    }
    
    // MARK: - Empty State
    
    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: !viewModel.searchQuery.isEmpty ? "magnifyingglass" : (viewModel.selectedFilter == .images ? "photo.on.rectangle" : "clipboard"))
                .font(.system(size: 48, weight: .light))
                .foregroundStyle(.secondary)

            VStack(spacing: 4) {
                Text(emptyStateTitle)
                    .multilineTextAlignment(.center)
                    .font(.headline)
                    .foregroundColor(.primary)
                
                Text(emptyStateSubtitle)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            if viewModel.canLoadOlderClips {
                loadOlderButton
            }
            if dismissHistory == nil, !viewModel.searchQuery.isEmpty {
                Button("Clear Search") {
                    viewModel.searchQuery = ""
                    isSearchFocused = true
                }
                .disabled(exportSelection != nil)
            }
            if viewModel.selectedFilter != .all || viewModel.selectedApp != "all" {
                Button("Clear Filters") {
                    viewModel.selectedFilter = .all
                    viewModel.selectedApp = "all"
                }
                .disabled(exportSelection != nil)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private var loadOlderButton: some View {
        Button(viewModel.historyLoadFailed ? String(localized: "Retry") : String(localized: "Load Older Clips")) {
            Task { await viewModel.loadMore() }
        }
    }

    private var emptyStateTitle: LocalizedStringKey {
        if viewModel.historyLoadFailed { return "Couldn’t load clipboard history" }
        if viewModel.canLoadOlderClips { return "More clips available" }
        if !viewModel.searchQuery.isEmpty {
            return "No results"
        }
        if viewModel.selectedApp != "all" {
            return "No items from this app"
        }
        switch viewModel.selectedFilter {
        case .all: return "No clipboard history"
        case .text: return "No text items"
        case .images: return "No images"
        }
    }
    
    private var emptyStateSubtitle: LocalizedStringKey {
        if viewModel.historyLoadFailed { return "Try loading your clips again" }
        if viewModel.canLoadOlderClips {
            return viewModel.items.isEmpty ? "Load older clips to continue" : "Check older clips or adjust the filters"
        }
        if !viewModel.searchQuery.isEmpty {
            if viewModel.selectedFilter != .all || viewModel.selectedApp != "all" {
                return "Try another search or change the filters"
            }
            return "Try a different search term"
        }
        if viewModel.selectedApp != "all" {
            return "Copy something from \(appDisplayName(for: viewModel.selectedApp))"
        }
        switch viewModel.selectedFilter {
        case .all: return "Copied items will appear here"
        case .text: return "Copy text to see it here"
        case .images: return "Copy images to see them here"
        }
    }
    
    // MARK: - Items List
    
    private var itemsList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 2) {
                    let visible = viewModel.filteredItems
                    ForEach(visible) { item in
                        exportableRow(item)
                            .id(item.id)
                            .onAppear {
                                if item.id == visible.last?.id && !viewModel.historyLoadFailed {
                                    Task { await viewModel.loadMore() }
                                }
                            }
                    }
                    if viewModel.canLoadOlderClips && viewModel.historyLoadFailed {
                        Text("Couldn’t load older clips")
                            .foregroundStyle(.secondary)
                        loadOlderButton
                    } else if viewModel.canLoadOlderClips && visible.count < viewModel.items.count {
                        loadOlderButton
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
            }
            .onChange(of: viewModel.selectedItemId) { oldId, newId in
                if let newId = newId {
                    withAnimation(.easeOut(duration: 0.15)) {
                        proxy.scrollTo(newId, anchor: .center)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func exportableRow(_ item: ClipItem) -> some View {
        if dismissHistory != nil {
            Button {
                viewModel.selectedItemId = item.id
                guard viewModel.selectedItem?.id == item.id else { return }
                copyFromKeyboard()
            } label: {
                ClipItemRow(item: item)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .background(RoundedRectangle(cornerRadius: 8).fill(backgroundColor(for: item)))
            .onHover { hoveredItemId = $0 ? item.id : nil }
        } else if exportSelection != nil {
            Toggle(isOn: Binding(
                get: { exportSelection?.contains(item.id) == true },
                set: { checked in
                    if checked { exportSelection?.insert(item.id) }
                    else { exportSelection?.remove(item.id) }
                }
            )) {
                ClipItemRow(item: item)
            }
            .toggleStyle(.checkbox)
            .disabled(isExportingSelection)
        } else {
            ClipItemRow(item: item)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(backgroundColor(for: item))
                )
                .contentShape(Rectangle())
                .onTapGesture {
                    viewModel.selectedItemId = item.id
                }
                .simultaneousGesture(
                    TapGesture(count: 2).onEnded {
                        DetailWindowController.shared.showDetail(for: item, viewModel: viewModel)
                    }
                )
                .onHover { isHovered in
                    hoveredItemId = isHovered ? item.id : nil
                }
                .contextMenu {
                    Button {
                        viewModel.copyToClipboard(item)
                    } label: {
                        Label("Copy", systemImage: "doc.on.doc")
                    }

                    Button {
                        Task { await viewModel.togglePinned(item) }
                    } label: {
                        Label(item.pinned ? String(localized: "Unpin") : String(localized: "Pin"),
                              systemImage: item.pinned ? "pin.slash" : "pin")
                            .help("Pin or unpin the selected clip (⌘P)")
                    }

                    if let app = item.sourceBundleId {
                        Button {
                            viewModel.selectedApp = app
                        } label: {
                            Label("Filter by \(appDisplayName(for: app))", systemImage: "line.3.horizontal.decrease.circle")
                        }
                    }

                    Divider()

                    Button(role: .destructive) {
                        Task { await viewModel.deleteItem(item) }
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                }
        }
    }
    
    private func backgroundColor(for item: ClipItem) -> Color {
        if viewModel.selectedItemId == item.id {
            return Color.accentColor.opacity(0.15)
        } else if hoveredItemId == item.id {
            return Color(NSColor.controlBackgroundColor).opacity(0.5)
        } else {
            return Color.clear
        }
    }
}

#Preview {
    PopoverView()
        .environmentObject(ClipboardViewModel())
        .environmentObject(AppSettings.shared)
}
