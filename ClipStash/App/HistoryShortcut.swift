import AppKit
import Carbon.HIToolbox
import SwiftUI

/// Only this chord is registered with macOS. Never observe other apps' key events.
@MainActor
final class HistoryShortcut: ObservableObject {
    typealias Install = @MainActor (@escaping () -> Void) -> (() -> Void)?

    // The old placeholder referred to Shift-Command-V. Do not adopt that opt-in
    // for a different shortcut, or silently replace Paste and Match Style.
    private static let preference = "quickHistoryShortcutEnabled"
    @Published private(set) var isEnabled = false
    @Published private(set) var unavailable = false
    private let defaults: UserDefaults
    private let install: Install
    private let show: () -> Void
    private var unregister: (() -> Void)?

    init(defaults: UserDefaults = .standard, install: Install? = nil,
         show: @escaping () -> Void) {
        self.defaults = defaults
        self.install = install ?? HistoryHotKey.install
        self.show = show
    }

    func restore() {
        if defaults.bool(forKey: Self.preference) { setEnabled(true) }
    }

    func setEnabled(_ enabled: Bool) {
        unavailable = false
        guard enabled != isEnabled else { return }
        if enabled {
            unregister = install { [weak self] in
                guard let self, self.isEnabled else { return }
                self.show()
            }
            isEnabled = unregister != nil
            unavailable = !isEnabled
        } else {
            stop()
        }
        defaults.set(isEnabled, forKey: Self.preference)
    }

    // Termination releases the key without clearing the user's choice.
    func stop() {
        isEnabled = false
        unregister?()
        unregister = nil
    }
}

@MainActor
enum HistoryHotKey {
    static let key = UInt32(kVK_ANSI_V)
    static let modifiers = UInt32(controlKey | optionKey | cmdKey)
    static let identifier = EventHotKeyID(signature: 0x436C5374, id: 1) // ClSt
    private static var action: (() -> Void)?

    static func handle(_ event: EventRef?, action: () -> Void) -> OSStatus {
        guard let event, GetEventClass(event) == kEventClassKeyboard,
              GetEventKind(event) == kEventHotKeyPressed else { return OSStatus(eventNotHandledErr) }
        var id = EventHotKeyID()
        let status = GetEventParameter(event, EventParamName(kEventParamDirectObject),
                                       EventParamType(typeEventHotKeyID), nil,
                                       MemoryLayout<EventHotKeyID>.size, nil, &id)
        guard status == noErr, id.signature == identifier.signature, id.id == identifier.id else {
            return OSStatus(eventNotHandledErr)
        }
        action()
        return noErr
    }

    static func install(_ show: @escaping () -> Void) -> (() -> Void)? {
        guard action == nil else { return nil }
        let target = GetApplicationEventTarget()
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        var handler: EventHandlerRef?
        let status = InstallEventHandler(target, { _, event, _ in
            MainActor.assumeIsolated {
                guard let action = HistoryHotKey.action else { return OSStatus(eventNotHandledErr) }
                return HistoryHotKey.handle(event, action: action)
            }
        }, 1, &spec, nil, &handler)
        guard status == noErr, let handler else { return nil }

        var hotKey: EventHotKeyRef?
        guard RegisterEventHotKey(key, modifiers, identifier, target, OptionBits(kEventHotKeyExclusive),
                                  &hotKey) == noErr, let hotKey else {
            RemoveEventHandler(handler)
            return nil
        }
        action = show
        return {
            action = nil
            UnregisterEventHotKey(hotKey)
            RemoveEventHandler(handler)
        }
    }
}

/// Reuse the menu's history without switching away from the app the user is writing in.
@MainActor
final class HistoryPanel: NSPanel {
    private var model: ClipboardViewModel?
    override var canBecomeKey: Bool { true }

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 400, height: 480),
                   styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: true)
        title = String(localized: "ClipStash History")
        isFloatingPanel = true
        isOpaque = false
        backgroundColor = .clear
        isReleasedWhenClosed = false
        hasShadow = true
        hidesOnDeactivate = false
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
    }

    func present() {
        guard !isVisible else { return }
        let viewModel = ClipboardViewModel()
        model = viewModel
        let history = PopoverView(dismissHistory: { [weak self, weak viewModel] in
            guard let self, let viewModel, self.model === viewModel else { return }
            self.dismissHistory()
        })
            .environmentObject(viewModel)
            .environmentObject(AppSettings.shared)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        contentViewController = NSHostingController(rootView: history)
        center()
        makeKeyAndOrderFront(nil)
    }

    override func resignKey() {
        super.resignKey()
        if attachedSheet == nil { dismissHistory() }
    }

    func dismissHistory() {
        guard let model else { return }
        self.model = nil
        model.cancelPendingCopy()
        orderOut(nil)
        contentViewController = nil
    }
}
