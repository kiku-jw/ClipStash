import SwiftUI
import AppKit

/// ViewModel for clipboard history list
@MainActor
final class ClipboardViewModel: ObservableObject {
    @Published var items: [ClipItem] = []
    @Published var searchQuery = ""
    @Published var isLoading = false
    @Published var hasMore = false
    @Published private(set) var historyLoadFailed = false
    @Published var selectedItemId: Int64?
    @Published var selectedFilter: ClipFilter = .all
    @Published var selectedApp: String = "all"
    @Published var error: String?
    
    private let pageSize = 50
    private var loadGeneration: UInt64 = 0
    private var pageQuery = ""
    private var copyRequest: UInt64 = 0
    private let injectedStorage: StorageManager?
    private let injectedPasteboard: NSPasteboard?

    // Resolve production singletons only when an action needs them, never at host startup.
    private var storage: StorageManager { injectedStorage ?? .shared }
    private var pasteboard: NSPasteboard { injectedPasteboard ?? .general }

    init() {
        injectedStorage = nil
        injectedPasteboard = nil
    }

    init(storage: StorageManager, pasteboard: NSPasteboard) {
        injectedStorage = storage
        injectedPasteboard = pasteboard
    }
    
    // MARK: - Loading
    
    func loadInitial() async {
        await reloadHistory(limit: pageSize)
    }

    private func reloadHistory(limit: Int) async {
        loadGeneration &+= 1
        pageQuery = searchQuery
        hasMore = true
        items = []
        error = nil

        await loadPage(limit: limit)
    }

    var canLoadOlderClips: Bool {
        !isLoading && hasMore && searchQuery == pageQuery
    }

    func loadMore() async {
        guard canLoadOlderClips else { return }
        loadGeneration &+= 1
        let generation = loadGeneration
        let app = selectedApp
        let filter = selectedFilter
        let previousCount = filteredItems.count
        // A page with no matches leaves the last visible row on screen, so it won't appear again.
        repeat {
            let offset = items.count
            await loadPage(limit: pageSize)
            guard generation == loadGeneration, searchQuery == pageQuery,
                  selectedApp == app, selectedFilter == filter,
                  error == nil, items.count > offset else { return }
        } while hasMore && filteredItems.count == previousCount
    }

    private func loadPage(limit: Int) async {
        let generation = loadGeneration
        let query = pageQuery
        isLoading = true
        defer {
            if generation == loadGeneration { isLoading = false }
        }

        do {
            if historyLoadFailed {
                try await storage.open()
                guard generation == loadGeneration, query == searchQuery else { return }
            }
            let newItems: [ClipItem]
            if query.isEmpty {
                newItems = try await storage.fetchItems(limit: limit, offset: items.count)
            } else {
                newItems = try await storage.search(query: query, limit: limit, offset: items.count)
            }
            guard generation == loadGeneration, query == searchQuery else { return }
            if historyLoadFailed {
                historyLoadFailed = false
                error = nil
            }
            items.append(contentsOf: newItems)
            hasMore = newItems.count >= limit
        } catch {
            guard generation == loadGeneration, query == searchQuery else { return }
            historyLoadFailed = true
            self.error = "Couldn’t load clipboard history."
        }
    }

    func availableApps() async throws -> [String] {
        try await storage.getUniqueApps()
    }

    func refresh() async {
        await loadInitial()
    }
    
    func search() async {
        await loadInitial()
    }
    
    // MARK: - Actions

    func exportSelected(_ ids: Set<Int64>, to directory: URL) async throws -> ExportService.ExportResult {
        let hasScopedAccess = directory.startAccessingSecurityScopedResource()
        defer {
            if hasScopedAccess { directory.stopAccessingSecurityScopedResource() }
        }
        return try await ExportService(storage: storage).exportNewFolder(
            scope: .selected(ids.sorted()), format: .markdown, includeImageRefs: true,
            destinationDir: ExportDestinationPicker.uniqueExportDirectory(inside: directory)
        )
    }
    
    func copyToClipboard(_ item: ClipItem, completion: @escaping (Bool) -> Void = { _ in }) {
        copyRequest &+= 1
        let request = copyRequest
        let pasteboard = self.pasteboard

        switch item.type {
        case .text:
            guard let text = item.textContent else {
                completion(false)
                return
            }
            pasteboard.clearContents()
            completion(pasteboard.setString(text, forType: .string))
        case .image:
            guard let imagePath = item.imagePath else {
                completion(false)
                return
            }
            let changeCount = pasteboard.changeCount
            Task {
                let url = await storage.imageURL(for: imagePath)
                guard request == copyRequest,
                      let image = NSImage(contentsOf: url), image.isValid,
                      pasteboard.changeCount == changeCount else {
                    completion(false)
                    return
                }
                pasteboard.clearContents()
                completion(pasteboard.writeObjects([image]))
            }
        }
    }

    func deleteItem(_ item: ClipItem) async {
        let generation = loadGeneration
        let wasLoading = isLoading
        do {
            try await storage.delete(id: item.id)
            if wasLoading || isLoading || generation != loadGeneration {
                // An overlapping read may have used the pre-delete offset against the updated store.
                await reloadHistory(limit: max(pageSize, items.count))
            } else {
                items.removeAll { $0.id == item.id }
            }
        } catch {
            self.error = error.localizedDescription
        }
    }
    
    func togglePinned(_ item: ClipItem) async {
        do {
            try await storage.togglePinned(id: item.id)
            if let index = items.firstIndex(where: { $0.id == item.id }) {
                items[index].pinned.toggle()
            }
            // Re-sort to move pinned items to top
            await refresh()
        } catch {
            self.error = error.localizedDescription
        }
    }
    
    func clearHistory(keepPinned: Bool) async {
        do {
            try await storage.clearAll(keepPinned: keepPinned)
            await refresh()
        } catch {
            self.error = error.localizedDescription
        }
    }
    
    // MARK: - Keyboard Navigation
    
    var filteredItems: [ClipItem] {
        var result = items

        // Filter by type
        switch selectedFilter {
        case .all: break
        case .text:
            result = result.filter { $0.type == .text }
        case .images:
            result = result.filter { $0.type == .image }
        }

        // Filter by app
        if selectedApp != "all" {
            result = result.filter { $0.sourceBundleId == selectedApp }
        }

        return result
    }

    // The text field changes before the debounced results arrive.
    private var keyboardItems: [ClipItem] {
        searchQuery == pageQuery ? filteredItems : []
    }

    func selectPrevious() {
        let visible = keyboardItems
        guard let index = visible.firstIndex(where: { $0.id == selectedItemId }), index > 0 else {
            selectedItemId = visible.first?.id
            return
        }
        selectedItemId = visible[index - 1].id
    }

    func selectNext() {
        let visible = keyboardItems
        guard let index = visible.firstIndex(where: { $0.id == selectedItemId }),
              index < visible.count - 1 else {
            selectedItemId = visible.first?.id
            return
        }
        selectedItemId = visible[index + 1].id
    }

    func copySelected() {
        if let selectedItem { copyToClipboard(selectedItem) }
    }

    /// Quick History can use the first match, but never a row from a previous query.
    var quickResult: ClipItem? {
        let visible = keyboardItems
        return visible.first { $0.id == selectedItemId } ?? visible.first
    }

    func cancelPendingCopy() {
        copyRequest &+= 1
    }

    func copyQuickResult(completion: @escaping (Bool) -> Void) {
        guard let item = quickResult else {
            completion(false)
            return
        }
        copyToClipboard(item, completion: completion)
    }

    func deleteSelected() async {
        if let selectedItem { await deleteItem(selectedItem) }
    }

    func togglePinnedSelected() async {
        if let selectedItem { await togglePinned(selectedItem) }
    }

    var selectedItem: ClipItem? {
        keyboardItems.first { $0.id == selectedItemId }
    }
}
