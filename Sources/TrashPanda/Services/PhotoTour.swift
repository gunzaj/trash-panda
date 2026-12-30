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
            let trash = vm.trashSize
            vm.trashSize = .locked
            await pause(0.8)
            shoot("02b-trash-locked-\(tone)", folder)
            vm.trashSize = trash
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
        if let card = vm.sniffTest.deck(vm).first {
            await press(.rightArrow)
            await pause(0.2)
            shoot("06b-sniff-toss", folder)
            await pause(1.2)
            print("CLICKS \(vm.selectedIDs == [card.id] ? "PASS" : "FAIL"): right arrow picks the top card")
            await press(.command("z"))
            await pause(0.4)
            print("CLICKS \(vm.selectedIDs.isEmpty ? "PASS" : "FAIL"): undo takes it back")
        }

        await tryTheMouse(vm)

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
        await pause(1.1)
        shoot("10-feast-early", folder)
        await pause(1.1)
        shoot("10-feast-late", folder)
        for _ in 0..<40 where vm.feast?.showsReceipt != true { await pause(0.1) }
        await pause(0.7)
        shoot("11-receipt-printing", folder)
        await pause(2.0)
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

    /// Real mouse events on the stage: click, drag to the can, drag and miss, click an outline.
    private static func tryTheMouse(_ vm: AppViewModel) async {
        guard let window = NSApp.windows.first(where: { $0.isVisible && $0.styleMask.contains(.titled) }) else { return }
        vm.openSection(.overview)
        vm.clearSelection()
        await pause(0.8)
        let scroller = NSScroller.preferredScrollerStyle == .legacy ? NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy) : 0
        let layout = StageLayout(size: CGSize(width: window.frame.width - 264 - scroller, height: StageLayout.height))
        let slots = layout.slots(for: vm.safeItems.count)
        let snacks = vm.safeItems.sorted { $0.sizeBytes > $1.sizeBytes }.map(\.id)
        func spot(_ p: CGPoint) -> CGPoint { CGPoint(x: 250 + p.x, y: window.contentLayoutRect.maxY - p.y) }
        func check(_ what: String, _ expected: Set<String>) {
            print("CLICKS \(vm.selectedIDs == expected ? "PASS" : "FAIL"): \(what)")
        }

        await drag(in: window, from: spot(slots[0]), to: spot(slots[0]))
        await pause(0.9)
        check("click feeds a snack", [snacks[0]])
        await drag(in: window, from: spot(slots[3]), to: spot(Logo.mouth(in: layout.art)))
        await pause(0.9)
        check("drag to the can feeds it", [snacks[0], snacks[3]])
        await drag(in: window, from: spot(slots[1]), to: spot(CGPoint(x: 240, y: 330)))
        await pause(0.9)
        check("drag and miss picks nothing", [snacks[0], snacks[3]])
        await drag(in: window, from: spot(slots[0]), to: spot(slots[0]))
        await pause(0.4)
        check("click an outline takes it back", [snacks[3]])
        vm.clearSelection()
    }

    private static func drag(in window: NSWindow, from: CGPoint, to: CGPoint) async {
        func send(_ type: NSEvent.EventType, _ point: CGPoint) {
            guard let event = NSEvent.mouseEvent(
                with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: type == .leftMouseUp ? 0 : 1
            ) else { return }
            NSApp.postEvent(event, atStart: false)
        }
        send(.leftMouseDown, from)
        await pause(0.05)
        if from != to {
            for step in 1...10 {
                let t = CGFloat(step) / 10
                send(.leftMouseDragged, CGPoint(x: from.x + (to.x - from.x) * t, y: from.y + (to.y - from.y) * t))
                await pause(0.03)
            }
        }
        send(.leftMouseUp, to)
    }

    private enum Key { case rightArrow, command(String) }

    private static func press(_ key: Key) async {
        guard let window = NSApp.windows.first(where: { $0.isVisible && $0.styleMask.contains(.titled) }) else { return }
        let text: String, code: UInt16, flags: NSEvent.ModifierFlags
        switch key {
        case .rightArrow: (text, code, flags) = ("\u{F703}", 124, [.function, .numericPad])
        case .command(let letter): (text, code, flags) = (letter, 6, [.command])
        }
        for type in [NSEvent.EventType.keyDown, .keyUp] {
            guard let event = NSEvent.keyEvent(
                with: type, location: .zero, modifierFlags: flags, timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber, context: nil, characters: text, charactersIgnoringModifiers: text,
                isARepeat: false, keyCode: code
            ) else { continue }
            NSApp.postEvent(event, atStart: false)
        }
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
        await checkTheTrash(vm, atLeast: item.sizeBytes)
        print("REAL \(stillThere && gone && moved ? "PASS" : "FAIL"): untouched until confirmed \(stillThere), moved after \(gone), receipt matches \(moved)")
    }

    /// The Trash card shows a real size when macOS allows it, and never a false zero when it doesn't.
    private static func checkTheTrash(_ vm: AppViewModel, atLeast bytes: Int64) async {
        for _ in 0..<80 where vm.isScanning { await pause(0.5) }
        let open = vm.trashSize
        print("TRASH \(open == .locked || (open.bytes ?? 0) >= bytes ? "PASS" : "FAIL"): after the meal it reads \(open)")

        // Take the read permission away, the way macOS does without Full Disk Access, and come back to the app.
        let path = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".Trash").path
        let closed = chmod(path, 0) == 0
        NotificationCenter.default.post(name: NSApplication.didBecomeActiveNotification, object: NSApp)
        await pause(1.5)
        print("TRASH \(vm.trashSize == .locked ? "PASS" : "FAIL"): unreadable (chmod worked: \(closed)) reads \(vm.trashSize)")
        _ = chmod(path, 0o700)
        NotificationCenter.default.post(name: NSApplication.didBecomeActiveNotification, object: NSApp)
        await pause(1.5)
        print("TRASH \(vm.trashSize == open ? "PASS" : "FAIL"): readable again reads \(vm.trashSize)")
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
