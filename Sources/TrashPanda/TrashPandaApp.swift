import AppKit
import SwiftUI

final class TrashPandaAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.activate(ignoringOtherApps: true)
        DispatchQueue.main.async {
            if let win = NSApplication.shared.windows.first {
                win.setContentSize(NSSize(width: 1160, height: 800))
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
                .onAppear {
                    #if DEBUG
                    PhotoTour.startIfRequested(viewModel)
                    #endif
                }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1160, height: 800)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("Scan") {
                Button("Sniff Again") {
                    viewModel.startScan()
                }
                .keyboardShortcut("r", modifiers: [.command])
                .disabled(viewModel.isScanning || viewModel.isCleaning)

                Button("Stop Sniffing") {
                    viewModel.cancelScan()
                }
                .keyboardShortcut(".", modifiers: [.command])
                .disabled(!viewModel.isScanning)

                Button("Pick All Safe Snacks") {
                    viewModel.selectSafeItems()
                }
                .keyboardShortcut("a", modifiers: [.command, .shift])
                .disabled(viewModel.safeItems.isEmpty || viewModel.isCleaning)

                Button("Start Sniff Test") {
                    viewModel.openSection(.sniffTest)
                }
                .keyboardShortcut("t", modifiers: [.command, .shift])
                .disabled(viewModel.checkFirstItems.isEmpty || viewModel.isCleaning)

                Divider()

                Button("Open the Trash") {
                    viewModel.openTrashInFinder()
                }
            }
        }
    }
}
