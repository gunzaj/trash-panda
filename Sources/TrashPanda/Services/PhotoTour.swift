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
        let environment = ProcessInfo.processInfo.environment
        guard !started, let path = environment["TRASHPANDA_TOUR"] else { return }
        // Without --demo this moves a planted file for real, so it only runs on GitHub's throwaway Macs.
        let planted = environment["GITHUB_ACTIONS"] == "true" ? environment["TRASHPANDA_PLANTED"] : nil
        guard viewModel.isDemo || planted != nil else { return }
        started = true
        setvbuf(stdout, nil, _IOLBF, 0)
        print("tour started, logo loaded: \(Logo.image != nil)")
        let folder = URL(fileURLWithPath: path, isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        Task { @MainActor in
            if viewModel.isDemo {
                await run(viewModel, folder: folder)
            } else if let planted {
                await runForReal(viewModel, planted: planted, folder: folder)
            }
            NSApp.terminate(nil)
        }
    }

    private static func run(_ vm: AppViewModel, folder: URL) async {
        vm.sounds.isMuted = true
        await pause(1.0)
        shoot("01-scanning", folder)
        await pause(2.5)
        for dark in [false, true] {
            NSApp.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
            let tone = dark ? "dark" : "light"
            vm.openSection(.overview)
            await pause(0.8)
            shoot("02-stage-\(tone)", folder)
            vm.openSection(.safe)
            vm.selectedIDs = Set(vm.safeItems.prefix(2).map(\.id))
            await pause(0.8)
            shoot("03-list-\(tone)", folder)
            vm.clearSelection()
            vm.openSection(.sniffTest)
            await pause(0.8)
            shoot("04-sniff-\(tone)", folder)
            vm.openSection(.den)
            await pause(0.8)
            shoot("05-den-\(tone)", folder)
        }
        NSApp.appearance = NSAppearance(named: .aqua)
        vm.openSection(.sniffTest)
        await pause(0.5)
        vm.sniffTest.offset = CGSize(width: 105, height: 10)
        await pause(0.4)
        shoot("06-sniff-drag", folder)
        vm.sniffTest.offset = .zero

        // Feed him three, through the same code a click uses
        vm.openSection(.overview)
        await pause(0.6)
        let layout = StageLayout(size: CGSize(width: 896, height: StageLayout.height))
        let slots = layout.slots(for: vm.safeItems.count)
        let biggest = vm.safeItems.sorted { $0.sizeBytes > $1.sizeBytes }
        let framesBefore = vm.stage.frameCount
        let clock = Date()
        for (index, item) in biggest.prefix(3).enumerated() {
            let snack = StageSnack(id: item.id, itemIDs: [item.id], title: item.title, symbol: item.systemImage, bytes: item.sizeBytes)
            vm.stage.toss(snack, from: slots[index], layout: layout, sounds: vm.sounds) { vm.selectedIDs.insert(item.id) }
            await pause(index == 2 ? 0.2 : 0.45)
        }
        let seconds = Date().timeIntervalSince(clock)
        print("stage frame rate: \(Int(Double(vm.stage.frameCount - framesBefore) / seconds)) fps")
        shoot("07-toss", folder)
        await pause(1.8)
        print("idle after toss: \(!vm.stage.isMoving)")
        vm.stage.hoveredID = biggest[3].id
        await pause(0.4)
        shoot("08-stage-picked", folder)
        vm.stage.hoveredID = nil

        vm.selectSafeItems()
        if let chewy = vm.checkFirstItems.first(where: \.allowsTrash) { vm.selectedIDs.insert(chewy.id) }
        vm.confirmMoveSelectedToTrash()
        await pause(1.0)
        shoot("09-confirm", folder)
        vm.executeMoveToTrash()
        await pause(1.5)
        shoot("10-feast", folder)
        await pause(6.0)
        shoot("11-receipt", folder)
        vm.dismissFeast()
        await pause(2.2)
        shoot("12-spotless", folder)
        NSApp.windows.first?.setContentSize(NSSize(width: 980, height: 640))
        await pause(0.8)
        shoot("13-small-window", folder)
        vm.openSection(.sniffTest)
        await pause(0.6)
        shoot("14-small-sniff", folder)
    }

    /// Scans the real home folder, feeds him exactly one planted cache and checks where it went.
    private static func runForReal(_ vm: AppViewModel, planted: String, folder: URL) async {
        vm.sounds.isMuted = true
        for _ in 0..<80 where vm.lastScannedAt == nil { await pause(0.5) }
        await pause(0.8)
        shoot("20-real-stage", folder)
        guard let item = vm.items.first(where: { $0.url.lastPathComponent == planted }) else {
            print("REAL FAIL: the scan didn't find \(planted)")
            return
        }
        print("real scan: \(vm.items.count) items, nothing picked by default: \(vm.selectedIDs.isEmpty), planted item is \(item.safety.label)")
        vm.selectedIDs = [item.id]
        vm.confirmMoveSelectedToTrash()
        await pause(0.8)
        let stillThere = FileManager.default.fileExists(atPath: item.url.path)
        vm.executeMoveToTrash()
        for _ in 0..<40 where vm.feast?.showsReceipt != true { await pause(0.25) }
        await pause(2.0)
        shoot("21-real-receipt", folder)
        let gone = !FileManager.default.fileExists(atPath: item.url.path)
        let moved = vm.lastCleanResult?.movedIDs == [item.id]
        print("REAL \(stillThere && gone && moved ? "PASS" : "FAIL"): untouched until confirmed \(stillThere), moved after \(gone), receipt matches \(moved)")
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
