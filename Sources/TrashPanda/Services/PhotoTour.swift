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
        vm.clearSelection()
        await pause(0.4)

        let framesBefore = vm.stage.frameCount
        let clock = Date()
        await pause(2)
        print("stage frame rate: \(Int(Double(vm.stage.frameCount - framesBefore) / Date().timeIntervalSince(clock))) fps")

        // Hold the biggest snack near his mouth
        vm.stage.draggedID = vm.safeItems.max { $0.sizeBytes < $1.sizeBytes }?.id
        vm.stage.dragOffset = CGSize(width: -135, height: 100)
        await pause(0.6)
        shoot("07b-drag", folder)
        vm.stage.draggedID = nil
        vm.stage.dragOffset = .zero

        vm.selectSafeItems()
        vm.confirmMoveSelectedToTrash()
        await pause(1.2)
        shoot("08-confirm", folder)
        vm.executeMoveToTrash()
        await pause(1.0)
        print("feast photo at \(vm.feast.map { Date().timeIntervalSince($0.started) } ?? -1)s, chewing lasts \(vm.feast?.chewingTime ?? -1)s")
        shoot("09-feast", folder)
        print("feast photo done at \(vm.feast.map { Date().timeIntervalSince($0.started) } ?? -1)s")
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

    /// A true screen capture where the Mac allows it. Otherwise the window draws itself into a bitmap,
    /// which needs no permission but misses canvases inside scroll views.
    private static func shoot(_ name: String, _ folder: URL) {
        guard let window = NSApp.windows.first(where: { $0.isVisible }) else {
            print("no window for \(name)")
            return
        }
        let target = window.attachedSheet ?? window
        let file = folder.appendingPathComponent(name + ".png")
        let camera = Process()
        camera.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        camera.arguments = ["-x", "-o", "-l\(target.windowNumber)", file.path]
        if (try? camera.run()) != nil {
            camera.waitUntilExit()
            if FileManager.default.fileExists(atPath: file.path) {
                print("shot \(name) (screen)")
                return
            }
        }
        guard let view = target.contentView, let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        try? bitmap.representation(using: .png, properties: [:])?.write(to: file)
        print("shot \(name) \(Int(view.bounds.width))x\(Int(view.bounds.height))")
    }
}
#endif
