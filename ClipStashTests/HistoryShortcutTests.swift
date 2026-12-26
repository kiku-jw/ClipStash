import SwiftUI
import AppKit
import Carbon.HIToolbox
import XCTest
@testable import ClipStash

final class HistoryShortcutTests: XCTestCase {
    func testBrazilianAndKoreanHistoryAndExportLabels() throws {
        let languages = Bundle.main.localizations
        XCTAssertTrue(languages.contains("pt-BR"))
        XCTAssertFalse(languages.contains("pt-PT"))
        for (language, history, export) in [
            ("pt-BR", "Histórico do ClipStash", "Arquivos: 2 · Itens: 17"),
            ("ko", "ClipStash 기록", "파일 2개 · 항목 17개")
        ] {
            let preferred = Bundle.preferredLocalizations(from: languages, forPreferences: [language, "en"])
            XCTAssertEqual(preferred.first, language)
            let url = try XCTUnwrap(Bundle.main.url(forResource: language, withExtension: "lproj"))
            let bundle = try XCTUnwrap(Bundle(url: url))
            func message(_ key: String) -> String {
                bundle.localizedString(forKey: key, value: nil, table: "Localizable")
            }
            XCTAssertEqual(message("ClipStash History"), history)
            XCTAssertEqual(String(format: message("Files: %lld · Items: %lld"), Int64(2), Int64(17)), export)
            XCTAssertTrue(message("Press ⌃⌥⌘V in any app to search your clipboard.").contains("⌃⌥⌘V"))
        }
    }

    @MainActor
    func testFreshInstallAndOldPlaceholderCannotClaimAKey() throws {
        let suite = "Shortcut-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let shortcut = HistoryShortcut(defaults: defaults, install: { _ in
            XCTFail("Registration must be opt-in")
            return nil
        }, show: { XCTFail() })
        shortcut.restore()
        XCTAssertFalse(shortcut.isEnabled)
        defaults.set(true, forKey: "globalHotkeyEnabled")
        shortcut.restore()
        XCTAssertFalse(shortcut.isEnabled)
        XCTAssertFalse(shortcut.unavailable)
        XCTAssertEqual(HistoryHotKey.key, UInt32(kVK_ANSI_V))
        XCTAssertEqual(HistoryHotKey.modifiers, UInt32(controlKey | optionKey | cmdKey))
    }

    @MainActor
    func testOptInInstallsOnceAndOnlyExplicitDisableForgetsPreference() throws {
        let suite = "Shortcut-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        var installed = 0, removed = 0, openings = 0
        var press: (() -> Void)?
        let install: HistoryShortcut.Install = { callback in
            installed += 1
            press = callback
            return { removed += 1 }
        }
        let shortcut = HistoryShortcut(defaults: defaults, install: install) { openings += 1 }
        shortcut.setEnabled(true)
        shortcut.setEnabled(true)
        shortcut.restore()
        XCTAssertTrue(shortcut.isEnabled)
        XCTAssertEqual(installed, 1)
        press?()
        XCTAssertEqual(openings, 1)
        shortcut.stop()
        shortcut.stop()
        press?()
        XCTAssertEqual(removed, 1)
        XCTAssertEqual(openings, 1)

        let next = HistoryShortcut(defaults: defaults, install: install) { openings += 1 }
        next.restore()
        XCTAssertTrue(next.isEnabled)
        XCTAssertEqual(installed, 2)
        press?()
        XCTAssertEqual(openings, 2)
        next.setEnabled(false)
        next.restore()
        press?()
        XCTAssertFalse(next.isEnabled)
        XCTAssertEqual(installed, 2)
        XCTAssertEqual(removed, 2)
        XCTAssertEqual(openings, 2)
    }

    @MainActor
    func testConflictNeverShowsAWorkingSwitchAndCanBeRetried() throws {
        let suite = "Shortcut-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        var busy = true
        let shortcut = HistoryShortcut(defaults: defaults, install: { _ in
            if busy { return nil }
            return {}
        }, show: {})
        shortcut.setEnabled(true)
        XCTAssertFalse(shortcut.isEnabled)
        XCTAssertTrue(shortcut.unavailable)
        busy = false
        shortcut.restore()
        XCTAssertFalse(shortcut.isEnabled)
        shortcut.setEnabled(true)
        XCTAssertTrue(shortcut.isEnabled)
        XCTAssertFalse(shortcut.unavailable)
        shortcut.stop()
        busy = true
        shortcut.restore()
        XCTAssertTrue(shortcut.unavailable)
        XCTAssertFalse(shortcut.isEnabled)
        busy = false
        shortcut.restore()
        XCTAssertFalse(shortcut.isEnabled)
    }

    @MainActor
    func testCarbonDispatchAcceptsOnlyOurPressedEvent() throws {
        var hits = 0
        func dispatch(_ keyID: EventHotKeyID?, kind: UInt32 = UInt32(kEventHotKeyPressed)) throws -> OSStatus {
            var value: EventRef?
            XCTAssertEqual(CreateEvent(nil, OSType(kEventClassKeyboard), kind, 0, 0, &value), noErr)
            let event = try XCTUnwrap(value)
            defer { ReleaseEvent(event) }
            if var id = keyID {
                XCTAssertEqual(SetEventParameter(event, EventParamName(kEventParamDirectObject),
                                                 EventParamType(typeEventHotKeyID),
                                                 MemoryLayout<EventHotKeyID>.size, &id), noErr)
            }
            return HistoryHotKey.handle(event) { hits += 1 }
        }
        let id = HistoryHotKey.identifier
        XCTAssertEqual(HistoryHotKey.handle(nil) { hits += 1 }, OSStatus(eventNotHandledErr))
        XCTAssertEqual(try dispatch(nil), OSStatus(eventNotHandledErr))
        XCTAssertEqual(try dispatch(.init(signature: id.signature, id: 2)), OSStatus(eventNotHandledErr))
        XCTAssertEqual(try dispatch(.init(signature: 0, id: 1)), OSStatus(eventNotHandledErr))
        XCTAssertEqual(try dispatch(id, kind: UInt32(kEventHotKeyReleased)), OSStatus(eventNotHandledErr))
        XCTAssertEqual(hits, 0)
        XCTAssertEqual(try dispatch(id), noErr)
        XCTAssertEqual(hits, 1)
    }

    @MainActor
    func testReturnUsesAVisibleResultAndDoesNotCopyDuringDebounce() async throws {
        let suffix = UUID().uuidString
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(suffix)
        let storage = StorageManager(baseDirectory: folder)
        let board = NSPasteboard(name: NSPasteboard.Name("HistoryShortcut-\(suffix)"))
        defer {
            board.releaseGlobally()
            try? FileManager.default.removeItem(at: folder)
        }
        try await storage.open()
        let model = ClipboardViewModel(storage: storage, pasteboard: board)
        for word in ["teal", "amber"] {
            _ = try await storage.insert(type: .text, textContent: word, imageData: nil,
                                         sourceBundleId: word, contentHash: word, byteSize: word.utf8.count)
        }
        await model.loadInitial()
        XCTAssertEqual(model.quickResult?.textContent, "amber")
        let sources = try await model.availableApps()
        XCTAssertEqual(Set(sources), Set(["teal", "amber"]))
        var results: [Bool] = []
        func copy() { model.copyQuickResult { results.append($0) } }
        copy()
        XCTAssertEqual(board.string(forType: .string), "amber")
        model.selectedItemId = try XCTUnwrap(model.items.last).id
        copy()
        XCTAssertEqual(board.string(forType: .string), "teal")
        model.selectedApp = "amber"
        copy()
        XCTAssertEqual(board.string(forType: .string), "amber")
        model.selectedApp = "all"
        model.searchQuery = "teal"
        XCTAssertNil(model.quickResult)
        let revision = board.changeCount
        copy()
        XCTAssertEqual(board.changeCount, revision)
        await model.search()
        copy()
        XCTAssertEqual(board.string(forType: .string), "teal")
        model.selectedFilter = .images
        XCTAssertNil(model.quickResult)
        copy()
        XCTAssertEqual(results, [true, true, true, false, true, false])
        XCTAssertEqual(board.string(forType: .string), "teal")
        await storage.close()
    }

    @MainActor
    func testFocusedPanelNavigatesCopiesAndClosesWithoutBecomingVisible() async throws {
        let suffix = UUID().uuidString
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(suffix)
        let storage = StorageManager(baseDirectory: folder)
        let board = NSPasteboard(name: NSPasteboard.Name("HistoryPanel-\(suffix)"))
        defer {
            board.releaseGlobally()
            try? FileManager.default.removeItem(at: folder)
        }
        try await storage.open()
        for text in ["first clip", "last clip"] {
            _ = try await storage.insert(type: .text, textContent: text, imageData: nil,
                                         sourceBundleId: "example.notes", contentHash: text, byteSize: text.utf8.count)
        }
        let model = ClipboardViewModel(storage: storage, pasteboard: board)
        let _ = NSApplication.shared
        let panel = HistoryPanel()
        defer { panel.contentViewController = nil }
        var dismissals = 0
        let history = PopoverView(dismissHistory: { dismissals += 1 })
            .environmentObject(model)
            .environmentObject(AppSettings())
        let controller = NSHostingController(rootView: history)
        panel.contentViewController = controller
        let host = controller.view
        host.frame = NSRect(x: 0, y: 0, width: 400, height: 480)
        func waitUntil(file: StaticString = #filePath, line: UInt = #line,
                       _ condition: () -> Bool) async throws {
            let end = ContinuousClock.now + .seconds(5)
            while !condition() && ContinuousClock.now < end {
                host.layoutSubtreeIfNeeded()
                try await Task.sleep(for: .milliseconds(20))
            }
            _ = try XCTUnwrap(condition() ? true : nil, "Expected panel state", file: file, line: line)
        }
        func searchField(in view: NSView) -> NSTextField? {
            if let field = view as? NSTextField, field.isEditable { return field }
            for child in view.subviews {
                if let field = searchField(in: child) { return field }
            }
            return nil
        }
        func send(_ characters: String, _ code: Int, _ modifiers: NSEvent.ModifierFlags = []) throws {
            // The event goes straight to this offscreen panel, never to the user's key window.
            let event = try XCTUnwrap(NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: modifiers,
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber, context: nil,
                characters: characters, charactersIgnoringModifiers: characters, isARepeat: false, keyCode: UInt16(code)))
            panel.sendEvent(event)
        }
        try await waitUntil { model.selectedItem?.textContent == "last clip" }
        // A hidden panel does not receive AppKit's normal key-window focus transfer.
        if !(panel.firstResponder is NSTextView) {
            let field = try XCTUnwrap(searchField(in: host))
            XCTAssertTrue(panel.makeFirstResponder(field))
        }
        try await waitUntil { panel.firstResponder is NSTextView }
        XCTAssertFalse(panel.isVisible)
        XCTAssertFalse(panel.isKeyWindow)
        try send("\u{F701}", kVK_DownArrow)
        try await waitUntil { model.selectedItem?.textContent == "first clip" }
        try send("\u{F700}", kVK_UpArrow)
        try await waitUntil { model.selectedItem?.textContent == "last clip" }
        // Deliberately send both events in the same turn of the event loop.
        try send("\u{F701}", kVK_DownArrow)
        try send("\r", kVK_Return)
        try await waitUntil { dismissals == 1 }
        XCTAssertEqual(board.string(forType: .string), "first clip")
        let copied = board.changeCount
        try send("p", kVK_ANSI_P, .command)
        try await waitUntil { model.items.first?.pinned == true && model.items.first?.textContent == "first clip" }
        try send("\u{1B}", kVK_Escape)
        try await waitUntil { dismissals == 2 }
        XCTAssertEqual(board.changeCount, copied)
        XCTAssertFalse(panel.isVisible)
        await storage.close()
    }
}
