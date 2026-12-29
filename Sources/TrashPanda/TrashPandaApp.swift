import AppKit
import SwiftUI

final class TrashPandaAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.activate(ignoringOtherApps: true)
        DispatchQueue.main.async {
            if let win = NSApplication.shared.windows.first {
                win.setContentSize(NSSize(width: 1120, height: 740))
                win.center()
                win.makeKeyAndOrderFront(nil)
            }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

@main
struct TrashPandaApp: App {
    @NSApplicationDelegateAdaptor(TrashPandaAppDelegate.self) private var appDelegate
    @StateObject private var viewModel = AppViewModel()

    var body: some Scene {
        WindowGroup("TrashPanda") {
            ContentView(viewModel: viewModel)
        }
        .defaultSize(width: 1120, height: 740)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("Scan") {
                Button("Scan Again") {
                    viewModel.startScan()
                }
                .keyboardShortcut("r", modifiers: [.command])
                .disabled(viewModel.isScanning || viewModel.isCleaning)

                Button("Cancel Scan") {
                    viewModel.cancelScan()
                }
                .keyboardShortcut(".", modifiers: [.command])
                .disabled(!viewModel.isScanning)

                Button("Pick Safe Snacks") {
                    viewModel.selectSafeItems()
                }
                .keyboardShortcut("a", modifiers: [.command, .shift])
                .disabled(viewModel.safeItems.isEmpty || viewModel.isCleaning)

                Divider()

                Button("Fish It Back (Open Trash)") {
                    viewModel.openTrashInFinder()
                }
            }
        }
    }
}
