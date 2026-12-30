import Foundation
import SwiftUI

/// Traffic-light safety classification shown on every discovered item.
enum SafetyLevel: String, CaseIterable, Identifiable, Sendable, Hashable {
    case safe
    case checkFirst
    case personal

    var id: String { rawValue }

    var label: String {
        switch self {
        case .safe:
            return "Safe Snacks"
        case .checkFirst:
            return "Chewy"
        case .personal:
            return "Not Food"
        }
    }

    var shortSubtitle: String {
        switch self {
        case .safe:
            return "Rebuilds automatically. Zero tummy aches."
        case .checkFirst:
            return "Check before tossing. May need a re-download."
        case .personal:
            return "Your personal files. Hands off. Never auto-selected."
        }
    }

    var color: Color {
        switch self {
        case .safe:
            return TPTheme.acid
        case .checkFirst:
            return TPTheme.mustard
        case .personal:
            return TPTheme.sky
        }
    }

    /// The same signal, dark enough to read as text on a card.
    var textColor: Color {
        switch self {
        case .safe:
            return TPTheme.acidText
        case .checkFirst:
            return TPTheme.mustardText
        case .personal:
            return TPTheme.skyText
        }
    }

    var systemImage: String {
        switch self {
        case .safe:
            return "checkmark.shield.fill"
        case .checkFirst:
            return "exclamationmark.triangle.fill"
        case .personal:
            return "doc.fill"
        }
    }
}

/// Grouping inside the scanner for clearer labels and filtering.
enum ItemCategory: String, CaseIterable, Sendable, Hashable {
    case appCache = "App & System Caches"
    case devCache = "Developer & AI Tool Caches"
    case projectDependencies = "Project Dependencies"
    case installers = "Old Installers"
    case devToolsAndModels = "Tools, Simulators & AI Models"
    case personalLargeFiles = "Large Personal Files"
}

/// Navigation sections in the left sidebar.
enum SidebarSection: String, CaseIterable, Identifiable, Hashable {
    case overview
    case safe
    case checkFirst
    case personal
    case sniffTest
    case den

    /// The four places that hold files. Sniff Test and the Den sit below them in the sidebar.
    static let files: [SidebarSection] = [.overview, .safe, .checkFirst, .personal]
    static let extras: [SidebarSection] = [.sniffTest, .den]

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: return "Dumpster Dive"
        case .safe: return "Safe Snacks"
        case .checkFirst: return "Chewy"
        case .personal: return "Not Food"
        case .sniffTest: return "Sniff Test"
        case .den: return "The Den"
        }
    }

    /// Plain-English explanation shown under each sidebar section.
    var pandaSubtitle: String {
        switch self {
        case .overview: return "See what the raccoon dug up"
        case .safe: return "Caches and logs. Toss them all and nothing breaks. Your Mac makes new ones when it needs to."
        case .checkFirst: return "Your Mac won't remake these. You'd have to download or set them up again, so check each one."
        case .personal: return "Files you made. He'll never suggest tossing them. They're listed so you can see what's big."
        case .sniffTest: return "One chewy item at a time. Keep it or toss it."
        case .den: return "Rank, shelf and badges"
        }
    }

    var systemImage: String {
        switch self {
        case .overview: return "trash.circle.fill"
        case .safe: return "checkmark.shield.fill"
        case .checkFirst: return "exclamationmark.triangle.fill"
        case .personal: return "folder.fill"
        case .sniffTest: return "nose.fill"
        case .den: return "crown.fill"
        }
    }

    var safetyFilter: SafetyLevel? {
        switch self {
        case .overview, .sniffTest, .den: return nil
        case .safe: return .safe
        case .checkFirst: return .checkFirst
        case .personal: return .personal
        }
    }
}

/// One concrete file or folder found on the user's Mac.
struct CleanupItem: Identifiable, Sendable, Hashable {
    let id: String
    let title: String
    let oneLineSummary: String
    let whatIsThis: String
    let whatHappensIfDeleted: String
    let safety: SafetyLevel
    let category: ItemCategory
    let url: URL
    let sizeBytes: Int64
    let lastModified: Date?
    let systemImage: String
    /// Optional extra tip (e.g., Docker prune note).
    let extraNote: String?
    /// When false, TrashPanda shows the item for information only and never moves it to Trash
    /// (used for Docker Desktop's virtual disk, which should be cleaned from inside Docker).
    let allowsTrash: Bool
    /// Optional Terminal command the user can copy for a guided cleanup.
    let guidedCommand: String?

    init(
        id: String,
        title: String,
        oneLineSummary: String,
        whatIsThis: String,
        whatHappensIfDeleted: String,
        safety: SafetyLevel,
        category: ItemCategory,
        url: URL,
        sizeBytes: Int64,
        lastModified: Date?,
        systemImage: String,
        extraNote: String?,
        allowsTrash: Bool = true,
        guidedCommand: String? = nil
    ) {
        self.id = id
        self.title = title
        self.oneLineSummary = oneLineSummary
        self.whatIsThis = whatIsThis
        self.whatHappensIfDeleted = whatHappensIfDeleted
        self.safety = safety
        self.category = category
        self.url = url
        self.sizeBytes = sizeBytes
        self.lastModified = lastModified
        self.systemImage = systemImage
        self.extraNote = extraNote
        self.allowsTrash = allowsTrash
        self.guidedCommand = guidedCommand
    }

    var formattedSize: String {
        ByteFormat.string(from: sizeBytes)
    }

    var formattedLastModified: String {
        guard let lastModified else { return "Unknown" }
        return lastModified.formatted(date: .abbreviated, time: .omitted)
    }

    var displayPath: String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let path = url.path
        if path == home {
            return "~"
        }
        if path.hasPrefix(home + "/") {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }

    // MARK: At-a-glance safety facts (plain English)

    var breaksAppsFact: String {
        if !allowsTrash {
            return "Not if you use Docker's own cleanup"
        }
        switch safety {
        case .safe:
            return "No — nothing breaks"
        case .checkFirst:
            return "Check first"
        case .personal:
            return "No — it's your own file"
        }
    }

    var comesBackFact: String {
        if !allowsTrash {
            return "Docker rebuilds what it needs"
        }
        switch safety {
        case .safe:
            return "Yes, automatically"
        case .checkFirst:
            return "Needs a re-download or setup"
        case .personal:
            return "No — it's your file"
        }
    }

    var undoFact: String {
        allowsTrash ? "Yes — goes to Trash" : "Guided cleanup — TrashPanda never moves it"
    }
}

/// Disk capacity snapshot for Macintosh HD (the volume hosting the user's home folder).
struct DiskStats: Sendable {
    let volumeName: String
    let totalBytes: Int64
    let freeBytes: Int64

    var usedBytes: Int64 {
        max(0, totalBytes - freeBytes)
    }

    var usedFraction: Double {
        guard totalBytes > 0 else { return 0 }
        return min(1.0, max(0.0, Double(usedBytes) / Double(totalBytes)))
    }

    var formattedTotal: String { ByteFormat.string(from: totalBytes) }
    var formattedFree: String { ByteFormat.string(from: freeBytes) }
    var formattedUsed: String { ByteFormat.string(from: usedBytes) }

    static let empty = DiskStats(volumeName: "Macintosh HD", totalBytes: 0, freeBytes: 0)
}

/// What TrashPanda knows about the Trash. "Couldn't look" must never read as "empty".
enum TrashSize: Equatable, Sendable {
    /// Nobody has looked yet.
    case unknown
    /// macOS refused. Reading the Trash needs Full Disk Access.
    case locked
    case measured(Int64)

    var bytes: Int64? {
        if case .measured(let bytes) = self { return bytes }
        return nil
    }
}

/// Complete result of one disk scan.
struct ScanResult: Sendable {
    let diskStats: DiskStats
    let items: [CleanupItem]
    let trashSize: TrashSize
    let skippedProtectedFolders: Int
    let scannedAt: Date
    /// True when the user pressed Cancel before the scan finished. Partial results are discarded.
    let wasCancelled: Bool
}

/// One item that could not be moved to Trash.
struct CleanFailure: Identifiable, Sendable {
    let id = UUID()
    let title: String
    let reason: String
}

/// Outcome of moving selected items to the macOS Trash.
struct CleanResult: Sendable {
    /// Which items actually made it, so the app never celebrates something that didn't move.
    let movedIDs: Set<String>
    let freedBytes: Int64
    let failures: [CleanFailure]

    var movedCount: Int { movedIDs.count }

    var formattedFreed: String {
        ByteFormat.string(from: freedBytes)
    }
}

enum SortOrder: String, CaseIterable, Identifiable {
    case largestFirst = "Largest first"
    case oldestFirst = "Oldest first"
    case nameAZ = "Name"

    var id: String { rawValue }
}

enum ByteFormat {
    static func string(from bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: max(0, bytes), countStyle: .file)
    }
}
