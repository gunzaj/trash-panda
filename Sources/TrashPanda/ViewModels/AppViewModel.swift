import AppKit
import Foundation
import SwiftUI

@MainActor
final class AppViewModel: ObservableObject {
    @Published var selectedSection: SidebarSection = .overview
    @Published var diskStats: DiskStats = .empty
    @Published var items: [CleanupItem] = []
    @Published var selectedIDs: Set<String> = []
    @Published var inspectedItemID: String?
    @Published var trashSize: TrashSize = .unknown
    @Published var skippedProtectedFolders: Int = 0
    @Published var lastScannedAt: Date?

    @Published var isScanning: Bool = false
    @Published var scanStatusMessage: String = "Ready to scan"
    @Published var scanWasCancelled: Bool = false

    @Published var searchText: String = ""
    @Published var sortOrder: SortOrder = .largestFirst

    @Published var showingConfirmSheet: Bool = false
    @Published var isCleaning: Bool = false
    @Published var cleanProgressText: String = ""
    @Published var cleanProgressFraction: Double = 0
    @Published var lastCleanResult: CleanResult?
    /// The cleanup on screen right now, from first bite to receipt.
    @Published var feast: Feast?
    @Published var copiedCommandMessage: String?

    let isDemo: Bool
    let diary: RaccoonDiary
    let sounds = SoundBox()
    let stage = StageModel()
    let sniffTest = SniffSession()

    private var demoEaten: Set<String> = []
    private let scanner = DiskScanner()
    private let cleaner = TrashCleaner()
    private var scanTask: Task<Void, Never>?
    private var scanGeneration = 0
    private var trashTask: Task<Void, Never>?

    init(isDemo: Bool = DemoData.isEnabled) {
        self.isDemo = isDemo
        self.diary = RaccoonDiary(demo: isDemo)
    }

    // MARK: - Derived Properties

    var safeItems: [CleanupItem] {
        items.filter { $0.safety == .safe && $0.allowsTrash }
    }

    var checkFirstItems: [CleanupItem] {
        items.filter { $0.safety == .checkFirst }
    }

    var personalItems: [CleanupItem] {
        items.filter { $0.safety == .personal }
    }

    var safeTotalBytes: Int64 {
        safeItems.reduce(0) { $0 + $1.sizeBytes }
    }

    var checkFirstTotalBytes: Int64 {
        checkFirstItems.reduce(0) { $0 + $1.sizeBytes }
    }

    var personalTotalBytes: Int64 {
        personalItems.reduce(0) { $0 + $1.sizeBytes }
    }

    var selectedItems: [CleanupItem] {
        items.filter { selectedIDs.contains($0.id) && $0.allowsTrash }
    }

    var selectedTotalBytes: Int64 {
        selectedItems.reduce(0) { $0 + $1.sizeBytes }
    }

    var inspectedItem: CleanupItem? {
        guard let inspectedItemID else { return nil }
        return items.first { $0.id == inspectedItemID }
    }

    func items(for section: SidebarSection) -> [CleanupItem] {
        let base: [CleanupItem]
        switch section {
        case .overview, .sniffTest, .den:
            base = items
        case .safe:
            base = safeItems
        case .checkFirst:
            base = checkFirstItems
        case .personal:
            base = personalItems
        }

        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let filtered: [CleanupItem]
        if trimmed.isEmpty {
            filtered = base
        } else {
            filtered = base.filter { item in
                item.title.localizedCaseInsensitiveContains(trimmed)
                    || item.oneLineSummary.localizedCaseInsensitiveContains(trimmed)
                    || item.displayPath.localizedCaseInsensitiveContains(trimmed)
            }
        }

        switch sortOrder {
        case .largestFirst:
            return filtered.sorted { $0.sizeBytes > $1.sizeBytes }
        case .oldestFirst:
            return filtered.sorted { ($0.lastModified ?? .distantPast) < ($1.lastModified ?? .distantPast) }
        case .nameAZ:
            return filtered.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        }
    }

    // MARK: - What he says

    /// The single line he says when nobody is feeding or pointing at anything.
    var pandaLine: String {
        if isScanning { return scanStatusMessage }
        if scanWasCancelled && lastScannedAt == nil { return "Fine. I'll sniff later." }
        if lastScannedAt == nil { return "Ready when you are." }
        if safeTotalBytes == 0 { return "Nothing left. I'll wait." }
        if selectedItems.isEmpty { return "I can smell your cache." }
        if safeItems.allSatisfy({ selectedIDs.contains($0.id) }) { return "That's all of it? Fine. Swallow." }
        return "Keep it coming."
    }

    // MARK: - Scanning

    func startScan() {
        scanTask?.cancel()
        scanGeneration += 1
        let generation = scanGeneration
        isScanning = true
        scanWasCancelled = false
        scanStatusMessage = "Sniffing through your folders…"
        if isDemo { return runDemoScan(generation) }

        let scannerRef = scanner
        scanTask = Task.detached(priority: .userInitiated) { [weak self] in
            let result = await scannerRef.scan { message in
                Task { @MainActor [weak self] in
                    guard let self, self.scanGeneration == generation, self.isScanning else { return }
                    self.scanStatusMessage = message
                }
            }

            await MainActor.run { [weak self] in
                guard let self, self.scanGeneration == generation else { return }
                if result.wasCancelled || Task.isCancelled {
                    self.isScanning = false
                    self.scanWasCancelled = true
                    self.scanStatusMessage = "Scan cancelled"
                    return
                }

                self.apply(result)
            }
        }
    }

    private func apply(_ result: ScanResult) {
        diskStats = result.diskStats
        items = result.items
        trashSize = result.trashSize
        skippedProtectedFolders = result.skippedProtectedFolders
        lastScannedAt = result.scannedAt

        // Keep only selections that still exist; never auto-select Chewy or personal files.
        let validIDs = Set(result.items.filter(\.allowsTrash).map(\.id))
        selectedIDs = selectedIDs.intersection(validIDs)

        if let currentInspected = inspectedItemID, !result.items.contains(where: { $0.id == currentInspected }) {
            inspectedItemID = nil
        }
        if inspectedItemID == nil {
            inspectedItemID = items(for: selectedSection).first?.id ?? result.items.first?.id
        }

        isScanning = false
        scanStatusMessage = "Scan complete"
    }

    /// The Trash changes while the app sits in the background, so look again whenever the user comes back.
    /// A running scan reads it anyway.
    func refreshTrash() {
        guard !isDemo, !isScanning, !isCleaning else { return }
        let generation = scanGeneration
        let scannerRef = scanner
        trashTask?.cancel()
        trashTask = Task.detached(priority: .utility) { [weak self] in
            let size = scannerRef.measureTrash()
            let disk = scannerRef.readDiskStats(for: FileManager.default.homeDirectoryForCurrentUser)
            guard !Task.isCancelled else { return }
            await MainActor.run { [weak self] in
                guard let self, self.scanGeneration == generation else { return }
                self.trashSize = size
                self.diskStats = disk
            }
        }
    }

    /// Demo mode never reads the disk. It plays back the sample items instead.
    private func runDemoScan(_ generation: Int) {
        for (index, place) in ["Sniffing app caches…", "Sniffing developer leftovers…", "Sniffing Downloads…"].enumerated() {
            after(Double(index) * 0.6) { [weak self] in
                guard let self, self.scanGeneration == generation, self.isScanning else { return }
                self.scanStatusMessage = place
            }
        }
        after(1.8) { [weak self] in
            guard let self, self.scanGeneration == generation, self.isScanning else { return }
            let eaten = DemoData.items.filter { self.demoEaten.contains($0.id) }
            self.apply(ScanResult(
                diskStats: DemoData.disk,
                items: DemoData.items.filter { !self.demoEaten.contains($0.id) },
                trashSize: .measured(1_300_000_000 + eaten.reduce(0) { $0 + $1.sizeBytes }),
                skippedProtectedFolders: 0, scannedAt: Date(), wasCancelled: false
            ))
        }
    }

    func cancelScan() {
        guard isScanning else { return }
        scanGeneration += 1
        scanTask?.cancel()
        scanTask = nil
        isScanning = false
        scanWasCancelled = true
        scanStatusMessage = lastScannedAt == nil
            ? "Scan cancelled"
            : "Scan cancelled — showing the previous results"
    }

    // MARK: - Selection

    func toggleSelection(for item: CleanupItem) {
        guard item.allowsTrash else { return }
        if selectedIDs.contains(item.id) {
            selectedIDs.remove(item.id)
        } else {
            selectedIDs.insert(item.id)
        }
    }

    func isSelected(_ item: CleanupItem) -> Bool {
        item.allowsTrash && selectedIDs.contains(item.id)
    }

    /// Selects ONLY green "Safe" items — never Check First, Your Files, or guided-cleanup items.
    func selectSafeItems() {
        let safeIDs = Set(safeItems.map(\.id))
        selectedIDs.formUnion(safeIDs)
    }

    func clearSelection() {
        selectedIDs.removeAll()
    }

    func openSection(_ section: SidebarSection) {
        selectedSection = section
        searchText = ""
        inspectedItemID = items(for: section).first?.id
    }

    /// The user chose to look at an item. Reading labels is worth a badge.
    func inspect(_ item: CleanupItem) {
        inspectedItemID = item.id
        diary.recordRead(item.id)
    }

    func revealInFinder(_ item: CleanupItem) {
        NSWorkspace.shared.activateFileViewerSelecting([item.url])
    }

    func openTrashInFinder() {
        diary.recordTrashVisit()
        let trashURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".Trash")
        NSWorkspace.shared.open(trashURL)
    }

    func openFullDiskAccessSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
            NSWorkspace.shared.open(url)
        }
    }

    func copyGuidedCommand(for item: CleanupItem) {
        guard let command = item.guidedCommand else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(command, forType: .string)
        copiedCommandMessage = "Copied “\(command)” — paste it into Terminal and press Return."
    }

    func dismissFeast() {
        guard let feast, feast.showsReceipt else { return }
        self.feast = nil
    }

    func confirmMoveSelectedToTrash() {
        guard !selectedItems.isEmpty else { return }
        showingConfirmSheet = true
    }

    func executeMoveToTrash() {
        let itemsToTrash = selectedItems.filter(\.allowsTrash)
        guard !itemsToTrash.isEmpty else { return }

        showingConfirmSheet = false
        isCleaning = true
        cleanProgressFraction = 0
        cleanProgressText = "Opening wide…"

        let safeIDs = Set(safeItems.map(\.id))
        let meal = Feast(items: itemsToTrash)
        feast = meal
        // Moving to the Trash is often instant. Let him chew before the receipt shows.
        after(meal.chewingTime) { [weak self] in
            guard let self, self.feast?.id == meal.id else { return }
            self.skipChewing()
        }

        if isDemo {
            demoEaten.formUnion(itemsToTrash.map(\.id))
            let total = itemsToTrash.reduce(0) { $0 + $1.sizeBytes }
            finishCleaning(CleanResult(movedIDs: Set(itemsToTrash.map(\.id)), freedBytes: total, failures: []), of: itemsToTrash, safeIDs: safeIDs)
            return
        }

        let cleanerRef = cleaner
        Task.detached(priority: .userInitiated) { [weak self] in
            let result = await cleanerRef.moveToTrash(items: itemsToTrash) { current, total, title in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.cleanProgressFraction = total > 0 ? Double(current) / Double(total) : 1.0
                    self.cleanProgressText = "Bite \(current) of \(total): \(title)"
                }
            }

            await MainActor.run { [weak self] in
                self?.finishCleaning(result, of: itemsToTrash, safeIDs: safeIDs)
            }
        }
    }

    /// Ends the animation. The receipt still waits for the real file moves.
    func skipChewing() {
        guard feast?.finishedChewing == false else { return }
        feast?.finishedChewing = true
        receiptAppeared()
    }

    private func finishCleaning(_ result: CleanResult, of eaten: [CleanupItem], safeIDs: Set<String>) {
        isCleaning = false
        lastCleanResult = result
        selectedIDs.removeAll()
        // Only what really moved, and only Safe Snacks, counts toward rank.
        let safeBytes = eaten
            .filter { $0.safety == .safe && result.movedIDs.contains($0.id) }
            .reduce(Int64(0)) { $0 + $1.sizeBytes }
        feast?.report = diary.recordMeal(
            safeBytes: safeBytes,
            finishedEverySafeItem: !safeIDs.isEmpty && safeIDs.isSubset(of: result.movedIDs)
        )
        feast?.result = result
        receiptAppeared()
        startScan()
    }

    private func receiptAppeared() {
        guard let feast, feast.showsReceipt, let result = feast.result, result.movedCount > 0 else { return }
        sounds.play(.burp)
    }
}
