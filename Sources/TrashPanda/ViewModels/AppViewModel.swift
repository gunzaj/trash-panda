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
    @Published var trashBytes: Int64 = 0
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
    @Published var showingSuccessBanner: Bool = false
    @Published var copiedCommandMessage: String?

    private let scanner = DiskScanner()
    private let cleaner = TrashCleaner()
    private var scanTask: Task<Void, Never>?
    private var scanGeneration = 0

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
        case .overview:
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

    // MARK: - TrashPanda mood (mascot reacts to the disk state)

    /// True right after a cleanup, until the user dismisses the banner or starts a new scan by hand.
    var justCleaned: Bool {
        showingSuccessBanner && lastCleanResult != nil
    }

    var pandaMood: PandaMood {
        if isCleaning { return .sniffing }
        if justCleaned { return .nom }
        if isScanning { return .sniffing }
        if scanWasCancelled && lastScannedAt == nil { return .cancelled }
        if lastScannedAt == nil { return .ready }
        return safeTotalBytes > 0 ? .jackpot : .hungry
    }

    var pandaHeadline: String {
        if isCleaning { return "Tossing snacks into the Trash…" }
        if justCleaned, let result = lastCleanResult {
            if result.movedCount == 0 {
                return "Hmm, nothing made it into the Trash."
            }
            return "Nom nom! Tossed \(result.formattedFreed) into the Trash."
        }
        if isScanning { return "Sniffing through your folders…" }
        if scanWasCancelled && lastScannedAt == nil { return "Sniffing stopped. The raccoon got distracted." }
        if lastScannedAt == nil { return "Ready to go dumpster diving?" }
        if safeTotalBytes > 0 {
            return "Jackpot! Found \(ByteFormat.string(from: safeTotalBytes)) of Safe Snacks."
        }
        return "Spotless! This raccoon is going hungry."
    }

    var pandaDetail: String {
        if isCleaning { return cleanProgressText.isEmpty ? "Moving items to your Mac's Trash…" : cleanProgressText }
        if justCleaned {
            return "Nothing was shredded — it's all in your Mac's Trash, so you can fish anything back out."
        }
        if isScanning { return scanStatusMessage }
        if scanWasCancelled && lastScannedAt == nil { return "Click Scan Again whenever you want the raccoon to keep looking." }
        if safeTotalBytes > 0 && lastScannedAt != nil {
            return "Safe Snacks rebuild automatically. Everything goes to Trash first, so you can undo anytime."
        }
        return "Everything goes to Trash first, so you can undo anytime."
    }

    // MARK: - Scanning

    func startScan() {
        scanTask?.cancel()
        scanGeneration += 1
        let generation = scanGeneration
        isScanning = true
        scanWasCancelled = false
        scanStatusMessage = "Sniffing through your folders…"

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

                self.diskStats = result.diskStats
                self.items = result.items
                self.trashBytes = result.trashBytes
                self.skippedProtectedFolders = result.skippedProtectedFolders
                self.lastScannedAt = result.scannedAt

                // Keep only selections that still exist; never auto-select Check First or Your Files.
                let validIDs = Set(result.items.filter(\.allowsTrash).map(\.id))
                self.selectedIDs = self.selectedIDs.intersection(validIDs)

                if let currentInspected = self.inspectedItemID, !result.items.contains(where: { $0.id == currentInspected }) {
                    self.inspectedItemID = nil
                }
                if self.inspectedItemID == nil {
                    self.inspectedItemID = self.items(for: self.selectedSection).first?.id ?? result.items.first?.id
                }

                self.isScanning = false
                self.scanStatusMessage = "Scan complete"
            }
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
        if selectedSection == .overview && !safeItems.isEmpty {
            selectedSection = .safe
            inspectedItemID = safeItems.sorted { $0.sizeBytes > $1.sizeBytes }.first?.id
        }
    }

    /// Selects only Safe items and opens the confirmation sheet. Nothing moves until the user confirms.
    func quickSafeClean() {
        guard !safeItems.isEmpty, !isScanning, !isCleaning else { return }
        selectedIDs = Set(safeItems.map(\.id))
        showingConfirmSheet = true
    }

    func clearSelection() {
        selectedIDs.removeAll()
    }

    func openSection(_ section: SidebarSection) {
        selectedSection = section
        searchText = ""
        inspectedItemID = items(for: section).first?.id
    }

    func revealInFinder(_ item: CleanupItem) {
        NSWorkspace.shared.activateFileViewerSelecting([item.url])
    }

    func openTrashInFinder() {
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

    func dismissSuccessBanner() {
        showingSuccessBanner = false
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
        cleanProgressText = "Tossing items into the Trash…"

        let cleanerRef = cleaner
        Task.detached(priority: .userInitiated) { [weak self] in
            let result = await cleanerRef.moveToTrash(items: itemsToTrash) { current, total, title in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.cleanProgressFraction = total > 0 ? Double(current) / Double(total) : 1.0
                    self.cleanProgressText = "Tossing \(current) of \(total): \(title)"
                }
            }

            await MainActor.run { [weak self] in
                guard let self else { return }
                self.isCleaning = false
                self.lastCleanResult = result
                self.selectedIDs.removeAll()
                self.showingSuccessBanner = true
                self.startScan()
            }
        }
    }
}
