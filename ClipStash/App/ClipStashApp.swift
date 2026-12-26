import SwiftUI
import AppKit

@main
struct ClipStashApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    var body: some Scene {
        MenuBarExtra(isInserted: .constant(!appDelegate.isRunningUnitTests)) {
            // The test host has no production content or singleton access.
            if appDelegate.isRunningUnitTests {
                EmptyView()
            } else {
                VStack(spacing: 0) {
                    PopoverView()
                        .environmentObject(appDelegate.viewModel)
                        .environmentObject(AppSettings.shared)

                    Divider()
                        .padding(.vertical, 4)

                    // Bottom bar - simplified
                    HStack(spacing: 12) {
                        SettingsLink {
                            Image(systemName: "gear")
                                .font(.system(size: 12))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Settings")
                        .help("Settings (includes About & Export)")

                        Spacer()

                        Button {
                            NSApplication.shared.terminate(nil)
                        } label: {
                            Image(systemName: "power")
                                .font(.system(size: 12))
                                .foregroundColor(.red)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Quit ClipStash")
                        .help("Quit ClipStash")
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
                }
            }
        } label: {
            Image(systemName: "list.clipboard")
                .accessibilityLabel("ClipStash History")
        }
        .menuBarExtraStyle(.window)
        
        SwiftUI.Settings {
            if appDelegate.isRunningUnitTests {
                EmptyView()
            } else {
                SettingsView()
                    .environmentObject(AppSettings.shared)
                    .environmentObject(appDelegate.historyShortcut)
            }
        }
    }
}

/// Helper to open a detail window for clipboard items
class DetailWindowController {
    static let shared = DetailWindowController()
    
    private var detailWindow: NSWindow?
    
    func showDetail(for item: ClipItem, viewModel: ClipboardViewModel) {
        // Close existing window if any
        detailWindow?.close()
        
        // Create new window
        let contentView = ItemDetailView(item: item, viewModel: viewModel)
        let hostingView = NSHostingController(rootView: contentView)
        
        let window = NSWindow(contentViewController: hostingView)
        window.title = String(localized: "Clipboard Item")
        window.styleMask = [.titled, .closable, .resizable]
        window.setContentSize(NSSize(width: 500, height: 400))
        window.center()
        window.level = .floating  // Stay on top
        window.makeKeyAndOrderFront(nil)
        
        // Activate app to bring window to front
        NSApp.activate(ignoringOtherApps: true)
        
        detailWindow = window
    }
}

