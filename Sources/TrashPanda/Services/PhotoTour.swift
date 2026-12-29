#if DEBUG
import AppKit
import SwiftUI

/// `TRASHPANDA_TOUR=<folder> TrashPanda --demo` walks through every screen with sample data and photographs each one.
/// (A path argument won't do: AppKit takes it for a document and opens no window.)
/// CI uses it. It isn't compiled into release builds.
@MainActor
enum PhotoTour {
    private static var started = false

    static func startIfRequested(_ viewModel: AppViewModel) {
        guard !started, viewModel.isDemo, let path = ProcessInfo.processInfo.environment["TRASHPANDA_TOUR"] else { return }
        started = true
        setvbuf(stdout, nil, _IOLBF, 0)
        print("tour started")
        let folder = URL(fileURLWithPath: path, isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        Task { @MainActor in
            await run(viewModel, folder: folder)
            NSApp.terminate(nil)
        }
    }

    private static func run(_ vm: AppViewModel, folder: URL) async {
        vm.sounds.isMuted = true
        await pause(1.0)
        shoot("01-scanning", folder)
        await pause(3.0)
        for dark in [false, true] {
            NSApp.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
            let tone = dark ? "dark" : "light"
            vm.clearSelection()
            vm.openSection(.overview)
            await pause(1.0)
            shoot("02-stage-\(tone)", folder)
            vm.openSection(.checkFirst)
            await pause(0.8)
            shoot("03-list-\(tone)", folder)
            vm.openSection(.sniffTest)
            await pause(0.8)
            shoot("04-sniff-\(tone)", folder)
            vm.openSection(.den)
            await pause(0.8)
            shoot("05-den-\(tone)", folder)
        }
        NSApp.appearance = NSAppearance(named: .aqua)
        vm.openSection(.sniffTest)
        await pause(0.6)
        vm.sniffTest.offset = CGSize(width: 105, height: 10)
        await pause(0.5)
        shoot("06-sniff-drag", folder)
        vm.sniffTest.offset = .zero
        vm.openSection(.overview)
        vm.selectedIDs = Set(vm.safeItems.sorted { $0.sizeBytes > $1.sizeBytes }.prefix(3).map(\.id))
        await pause(0.8)
        shoot("07-stage-picked", folder)
        vm.selectSafeItems()
        vm.confirmMoveSelectedToTrash()
        await pause(1.2)
        shoot("08-confirm", folder)
        vm.executeMoveToTrash()
        await pause(1.7)
        shoot("09-feast", folder)
        await pause(4.0)
        shoot("10-receipt", folder)
        vm.dismissFeast()
        await pause(2.6)
        shoot("11-spotless", folder)
        NSApp.windows.first?.setContentSize(NSSize(width: 980, height: 640))
        await pause(0.8)
        shoot("12-small-window", folder)
    }

    private static func pause(_ seconds: Double) async {
        try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }

    /// Draws the window into a bitmap from inside the app, so no screen-recording permission is needed.
    private static func shoot(_ name: String, _ folder: URL) {
        guard let window = NSApp.windows.first(where: { $0.isVisible }) else {
            print("no window for \(name)")
            return
        }
        let target = window.attachedSheet ?? window
        guard let view = target.contentView, let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        try? bitmap.representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent(name + ".png"))
        print("shot \(name) \(Int(view.bounds.width))x\(Int(view.bounds.height))")
    }
}
#endif
