import Foundation

/// Moves selected items to the macOS Trash — NEVER permanently deletes anything.
/// Call this from a background task so large folders never freeze the UI.
struct TrashCleaner: Sendable {
    enum SafetyError: LocalizedError {
        case outsideHomeDirectory
        case itemNoLongerExists
        case guidedCleanupOnly
        case protectedLocation
        case symbolicLink

        var errorDescription: String? {
            switch self {
            case .outsideHomeDirectory:
                return "Blocked for your safety: TrashPanda only touches items inside your home folder."
            case .itemNoLongerExists:
                return "This item was already moved or removed."
            case .guidedCleanupOnly:
                return "TrashPanda doesn't move this item to Trash. Use the guided cleanup command instead."
            case .protectedLocation:
                return "Blocked for your safety: this is a folder TrashPanda never moves as a whole."
            case .symbolicLink:
                return "Blocked for your safety: this item is a shortcut (symbolic link), so TrashPanda left it alone."
            }
        }
    }

    /// Folders that must never be trashed as a whole, even if something asked for them.
    private static let protectedRelativePaths: Set<String> = [
        "Library",
        "Library/Caches",
        "Library/Logs",
        "Desktop",
        "Documents",
        "Downloads",
        "Movies",
        "Music",
        "Pictures",
        "Applications",
        ".Trash"
    ]

    func moveToTrash(
        items: [CleanupItem],
        onProgress: @Sendable @escaping (Int, Int, String) -> Void
    ) async -> CleanResult {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser.standardizedFileURL
        let homeResolvedPath = home.resolvingSymlinksInPath().standardizedFileURL.path

        var movedIDs: Set<String> = []
        var freedBytes: Int64 = 0
        var failures: [CleanFailure] = []

        for (index, item) in items.enumerated() {
            onProgress(index + 1, items.count, item.title)

            guard item.allowsTrash else {
                failures.append(CleanFailure(title: item.title, reason: SafetyError.guidedCleanupOnly.localizedDescription))
                continue
            }

            let target = item.url.standardizedFileURL
            let targetPath = target.path

            guard targetPath.hasPrefix(home.path + "/"), targetPath != home.path else {
                failures.append(CleanFailure(title: item.title, reason: SafetyError.outsideHomeDirectory.localizedDescription))
                continue
            }

            let relative = String(targetPath.dropFirst(home.path.count + 1))
            if Self.protectedRelativePaths.contains(relative) && relative != "Library/Logs" {
                failures.append(CleanFailure(title: item.title, reason: SafetyError.protectedLocation.localizedDescription))
                continue
            }

            guard fm.fileExists(atPath: targetPath) else {
                failures.append(CleanFailure(title: item.title, reason: SafetyError.itemNoLongerExists.localizedDescription))
                continue
            }

            if (try? target.resourceValues(forKeys: [.isSymbolicLinkKey]))?.isSymbolicLink == true {
                failures.append(CleanFailure(title: item.title, reason: SafetyError.symbolicLink.localizedDescription))
                continue
            }

            // Resolve parent folders only, so a symlinked parent cannot point outside ~,
            // while a normal item is still trashed as itself (never its destination).
            let parentResolved = target.deletingLastPathComponent().resolvingSymlinksInPath().standardizedFileURL
            let resolvedCandidate = parentResolved.appendingPathComponent(target.lastPathComponent).standardizedFileURL.path
            guard resolvedCandidate.hasPrefix(homeResolvedPath + "/") else {
                failures.append(CleanFailure(title: item.title, reason: SafetyError.outsideHomeDirectory.localizedDescription))
                continue
            }

            do {
                try fm.trashItem(at: target, resultingItemURL: nil)
                movedIDs.insert(item.id)
                freedBytes += item.sizeBytes
            } catch {
                failures.append(CleanFailure(title: item.title, reason: error.localizedDescription))
            }
        }

        return CleanResult(
            movedIDs: movedIDs,
            freedBytes: freedBytes,
            failures: failures
        )
    }
}
