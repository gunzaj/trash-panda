import Darwin
import Foundation

/// Scans the user's home folder (~) on a background thread without ever touching system folders.
struct DiskScanner: Sendable {
    private static let appCacheMinBytes: Int64 = 50 * 1_000_000        // 50 MB
    private static let logsMinBytes: Int64 = 20 * 1_000_000            // 20 MB
    private static let nodeModulesMinBytes: Int64 = 50 * 1_000_000     // 50 MB
    private static let installerMinBytes: Int64 = 20 * 1_000_000       // 20 MB
    private static let largeFileMinBytes: Int64 = 250 * 1_000_000      // 250 MB

    private static let largePersonalExtensions: Set<String> = [
        // Videos & Screen Recordings
        "mp4", "mov", "mkv", "avi", "webm", "m4v", "prores",
        // Archives & Disk Images
        "zip", "tar", "gz", "tgz", "7z", "rar", "xz", "bz2", "iso"
    ]

    private static let sizeKeys: [URLResourceKey] = [
        .isRegularFileKey,
        .isDirectoryKey,
        .isSymbolicLinkKey,
        .isPackageKey,
        .fileSizeKey,
        .fileAllocatedSizeKey,
        .totalFileAllocatedSizeKey,
        .contentModificationDateKey
    ]

    /// Runs a full scan of the user's home directory. Stops early if the task is cancelled.
    func scan(progress: @Sendable @escaping (String) -> Void) async -> ScanResult {
        let fm = FileManager.default
        let homeURL = fm.homeDirectoryForCurrentUser.standardizedFileURL
        let homeResolved = homeURL.resolvingSymlinksInPath().standardizedFileURL

        progress("Sniffing around Macintosh HD…")
        let diskStats = readDiskStats(for: homeURL)

        var items: [CleanupItem] = []
        var seenPaths = Set<String>()
        var skippedProtected = 0
        var cancelled = false

        func appendIfNew(_ item: CleanupItem) {
            let key = item.url.standardizedFileURL.path
            guard !seenPaths.contains(key) else { return }
            seenPaths.insert(key)
            items.append(item)
        }

        func checkCancelled() -> Bool {
            if Task.isCancelled {
                cancelled = true
                return true
            }
            return false
        }

        // 1. Known Safe & Check-First Catalog Rules
        progress("Sniffing through developer & AI tool caches…")
        for rule in Catalog.rules {
            if checkCancelled() { break }
            let targetURL = homeURL.appendingPathComponent(rule.relativePath).standardizedFileURL
            guard isSafeScanTarget(targetURL, home: homeURL, homeResolved: homeResolved, fm: fm) else {
                continue
            }
            let measurement = measureSizeAndModifiedDate(of: targetURL, fm: fm)
            if measurement.cancelled { cancelled = true; break }
            skippedProtected += measurement.permissionErrors
            guard measurement.bytes >= rule.minimumBytes else { continue }

            appendIfNew(
                CleanupItem(
                    id: rule.id,
                    title: rule.title,
                    oneLineSummary: rule.oneLineSummary,
                    whatIsThis: rule.whatIsThis,
                    whatHappensIfDeleted: rule.whatHappensIfDeleted,
                    safety: rule.safety,
                    category: rule.category,
                    url: targetURL,
                    sizeBytes: measurement.bytes,
                    lastModified: measurement.lastModified,
                    systemImage: rule.systemImage,
                    extraNote: rule.extraNote,
                    allowsTrash: rule.allowsTrash,
                    guidedCommand: rule.guidedCommand
                )
            )
        }

        // 2. Large individual app caches inside ~/Library/Caches (> 50 MB)
        if !cancelled {
            progress("Sniffing through app caches…")
            let cachesURL = homeURL.appendingPathComponent("Library/Caches").standardizedFileURL
            if isSymbolicLink(cachesURL) {
                // Never follow a redirected Caches folder.
            } else if let cacheEntries = try? fm.contentsOfDirectory(
                at: cachesURL,
                includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey],
                options: [.skipsHiddenFiles]
            ) {
                for entry in cacheEntries {
                    if checkCancelled() { break }
                    let folderName = entry.lastPathComponent
                    if Catalog.isProtectedCacheFolder(folderName)
                        || Catalog.dedicatedLibraryCacheNames.contains(folderName) {
                        continue
                    }
                    guard isSafeScanTarget(entry, home: homeURL, homeResolved: homeResolved, fm: fm) else {
                        continue
                    }

                    let measurement = measureSizeAndModifiedDate(of: entry, fm: fm)
                    if measurement.cancelled { cancelled = true; break }
                    skippedProtected += measurement.permissionErrors
                    guard measurement.bytes >= Self.appCacheMinBytes else { continue }

                    let friendly = Catalog.friendlyAppCacheName(for: folderName)
                    appendIfNew(
                        CleanupItem(
                            id: "app-cache-\(folderName)",
                            title: "\(friendly) Cache",
                            oneLineSummary: "Temporary files saved by \(friendly) to load faster.",
                            whatIsThis: "\(friendly) stores temporary images, web assets, and scratch data in this cache folder so screens and media open faster.",
                            whatHappensIfDeleted: "Your settings, logins, and personal files stay completely safe. \(friendly) will quietly rebuild this cache as you use it.",
                            safety: .safe,
                            category: .appCache,
                            url: entry.standardizedFileURL,
                            sizeBytes: measurement.bytes,
                            lastModified: measurement.lastModified,
                            systemImage: "sparkles.rectangle.stack.fill",
                            extraNote: nil
                        )
                    )
                }
            } else if fm.fileExists(atPath: cachesURL.path) {
                skippedProtected += 1
            }
        }

        // 3. Old diagnostic / app logs inside ~/Library/Logs (> 20 MB)
        if !cancelled {
            progress("Sniffing through old logs…")
            let logsURL = homeURL.appendingPathComponent("Library/Logs").standardizedFileURL
            if isSafeScanTarget(logsURL, home: homeURL, homeResolved: homeResolved, fm: fm) {
                let measurement = measureSizeAndModifiedDate(of: logsURL, fm: fm)
                if measurement.cancelled { cancelled = true }
                skippedProtected += measurement.permissionErrors
                if !cancelled && measurement.bytes >= Self.logsMinBytes {
                    appendIfNew(
                        CleanupItem(
                            id: "user-library-logs",
                            title: "App Diagnostic Logs",
                            oneLineSummary: "Old text logs apps write in case something crashes.",
                            whatIsThis: "Apps on your Mac write plain-text activity and crash logs here to help developers troubleshoot bugs. Most people never read them, and they accumulate over months.",
                            whatHappensIfDeleted: "Completely safe — apps simply start fresh log files the next time they run.",
                            safety: .safe,
                            category: .appCache,
                            url: logsURL,
                            sizeBytes: measurement.bytes,
                            lastModified: measurement.lastModified,
                            systemImage: "doc.text.fill",
                            extraNote: nil
                        )
                    )
                }
            }
        }

        // 4. Inactive node_modules folders (depth-limited to 4 levels, > 50 MB)
        if !cancelled {
            progress("Sniffing through project folders…")
            let projectRoots = ["Desktop", "Documents", "Developer", "Projects", "Code", "src"]
            for rootName in projectRoots {
                if checkCancelled() { break }
                let rootURL = homeURL.appendingPathComponent(rootName).standardizedFileURL
                guard isSafeScanTarget(rootURL, home: homeURL, homeResolved: homeResolved, fm: fm) else { continue }
                let found = findNodeModules(in: rootURL, maxDepth: 4, fm: fm, skippedProtected: &skippedProtected)
                if Task.isCancelled { cancelled = true; break }
                for nodeURL in found {
                    if checkCancelled() { break }
                    guard isSafeScanTarget(nodeURL, home: homeURL, homeResolved: homeResolved, fm: fm) else { continue }
                    let measurement = measureSizeAndModifiedDate(of: nodeURL, fm: fm)
                    if measurement.cancelled { cancelled = true; break }
                    skippedProtected += measurement.permissionErrors
                    guard measurement.bytes >= Self.nodeModulesMinBytes else { continue }

                    let projectName = nodeURL.deletingLastPathComponent().lastPathComponent
                    var note: String? = nil
                    if let modified = measurement.lastModified,
                       Date().timeIntervalSince(modified) < 14 * 24 * 60 * 60 {
                        note = "This project changed in the last 2 weeks, so you may still be using it. Only move node_modules to Trash if you're happy to run 'npm install' again later."
                    }
                    appendIfNew(
                        CleanupItem(
                            id: "node-modules-\(nodeURL.path)",
                            title: "\(projectName) — node_modules",
                            oneLineSummary: "Downloaded JavaScript libraries for the '\(projectName)' project.",
                            whatIsThis: "This folder holds all the third-party JavaScript packages used by your '\(projectName)' project. Your own code is NOT inside node_modules — it lives right next to it.",
                            whatHappensIfDeleted: "Your source code is untouched. If you open '\(projectName)' again later, run 'npm install' (or pnpm/yarn) inside that folder to restore it in under a minute.",
                            safety: .checkFirst,
                            category: .projectDependencies,
                            url: nodeURL.standardizedFileURL,
                            sizeBytes: measurement.bytes,
                            lastModified: measurement.lastModified,
                            systemImage: "shippingbox.fill",
                            extraNote: note
                        )
                    )
                }
            }
        }

        // 5. Old .dmg and .pkg installers in ~/Downloads (> 20 MB)
        if !cancelled {
            progress("Sniffing through Downloads for old installers…")
            let downloadsURL = homeURL.appendingPathComponent("Downloads").standardizedFileURL
            if isSafeScanTarget(downloadsURL, home: homeURL, homeResolved: homeResolved, fm: fm),
               let downloadEntries = try? fm.contentsOfDirectory(
                at: downloadsURL,
                includingPropertiesForKeys: Self.sizeKeys,
                options: [.skipsHiddenFiles]
               ) {
                for entry in downloadEntries {
                    if checkCancelled() { break }
                    let ext = entry.pathExtension.lowercased()
                    guard ext == "dmg" || ext == "pkg" else { continue }
                    let values = try? entry.resourceValues(forKeys: Set(Self.sizeKeys))
                    guard values?.isRegularFile == true, values?.isSymbolicLink != true else { continue }
                    let bytes = allocatedBytes(values)
                    guard bytes >= Self.installerMinBytes else { continue }

                    let filename = entry.lastPathComponent
                    appendIfNew(
                        CleanupItem(
                            id: "installer-\(entry.path)",
                            title: filename,
                            oneLineSummary: "App installer file left over in your Downloads folder.",
                            whatIsThis: "A \(ext.uppercased()) file is the installer package you downloaded to put an app onto your Mac. Once you've dragged the app into Applications (or finished the installer), this file is no longer needed.",
                            whatHappensIfDeleted: "The installed app in your Applications folder keeps working normally. You only need to keep this file if you haven't installed the app yet.",
                            safety: .checkFirst,
                            category: .installers,
                            url: entry.standardizedFileURL,
                            sizeBytes: bytes,
                            lastModified: values?.contentModificationDate,
                            systemImage: "opticaldiscdrive.fill",
                            extraNote: nil
                        )
                    )
                }
            } else if fm.fileExists(atPath: downloadsURL.path) && !isSymbolicLink(downloadsURL) {
                skippedProtected += 1
            }
        }

        // 6. Large Personal Files (> 250 MB) in ~/Desktop, ~/Downloads, ~/Movies, ~/Documents
        if !cancelled {
            progress("Peeking at large personal videos & archives…")
            let personalRoots = ["Desktop", "Downloads", "Movies", "Documents"]
            for rootName in personalRoots {
                if checkCancelled() { break }
                let rootURL = homeURL.appendingPathComponent(rootName).standardizedFileURL
                guard isSafeScanTarget(rootURL, home: homeURL, homeResolved: homeResolved, fm: fm) else { continue }
                let largeFiles = findLargePersonalFiles(
                    in: rootURL,
                    maxDepth: 3,
                    fm: fm,
                    skippedProtected: &skippedProtected
                )
                if Task.isCancelled { cancelled = true; break }
                for file in largeFiles {
                    let ext = file.url.pathExtension.lowercased()
                    let isVideo = ["mp4", "mov", "mkv", "avi", "webm", "m4v", "prores"].contains(ext)
                    let kindLabel = isVideo ? "video or screen recording" : "archive file"
                    appendIfNew(
                        CleanupItem(
                            id: "personal-\(file.url.path)",
                            title: file.url.lastPathComponent,
                            oneLineSummary: "Large personal \(kindLabel) in ~/\(rootName).",
                            whatIsThis: "This is one of your own files — a large \(kindLabel) stored inside your \(rootName) folder. TrashPanda never selects personal files automatically.",
                            whatHappensIfDeleted: "This file moves to your Mac's Trash. Only delete it if you no longer need it or already have it backed up elsewhere.",
                            safety: .personal,
                            category: .personalLargeFiles,
                            url: file.url.standardizedFileURL,
                            sizeBytes: file.bytes,
                            lastModified: file.lastModified,
                            systemImage: isVideo ? "film.fill" : "doc.zipper",
                            extraNote: "Size shown is the space this file actually uses on your Mac's disk, not its size in iCloud."
                        )
                    )
                }
            }
        }

        // 7. Current Trash size (informational only)
        var trashSize = TrashSize.unknown
        if !cancelled {
            progress("Peeking into the Trash…")
            trashSize = measureTrash()
            if trashSize == .locked { skippedProtected += 1 }
            if Task.isCancelled { cancelled = true }
        }

        if cancelled {
            return ScanResult(
                diskStats: diskStats,
                items: [],
                trashSize: .unknown,
                skippedProtectedFolders: skippedProtected,
                scannedAt: Date(),
                wasCancelled: true
            )
        }

        items.sort { $0.sizeBytes > $1.sizeBytes }

        return ScanResult(
            diskStats: diskStats,
            items: items,
            trashSize: trashSize,
            skippedProtectedFolders: skippedProtected,
            scannedAt: Date(),
            wasCancelled: false
        )
    }

    /// Size of the Trash, or `.locked` when macOS won't let us list it.
    /// Without Full Disk Access the folder exists but can't be read, so adding up its files gives a false zero.
    func measureTrash() -> TrashSize {
        let fm = FileManager.default
        let homeURL = fm.homeDirectoryForCurrentUser.standardizedFileURL
        let trashURL = homeURL.appendingPathComponent(".Trash")
        if isSymbolicLink(trashURL) { return .unknown }
        do {
            _ = try fm.contentsOfDirectory(atPath: trashURL.path)
        } catch CocoaError.fileReadNoSuchFile, CocoaError.fileNoSuchFile {
            return .measured(0)
        } catch {
            return .locked
        }

        // Finder shows files deleted from iCloud Drive in the same Trash, but they live in their own folder.
        let iCloudTrashURL = homeURL.appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs/.Trash")
        var bytes: Int64 = 0
        for url in [trashURL, iCloudTrashURL] {
            let measurement = measureSizeAndModifiedDate(of: url, fm: fm)
            if measurement.cancelled { return .unknown }
            bytes += measurement.bytes
        }
        return .measured(bytes)
    }

    // MARK: - Helpers

    func readDiskStats(for url: URL) -> DiskStats {
        do {
            let values = try url.resourceValues(forKeys: [
                .volumeNameKey,
                .volumeTotalCapacityKey,
                .volumeAvailableCapacityForImportantUsageKey,
                .volumeAvailableCapacityKey
            ])
            let name = values.volumeName ?? "Macintosh HD"
            let total = Int64(values.volumeTotalCapacity ?? 0)
            let free = values.volumeAvailableCapacityForImportantUsage
                ?? Int64(values.volumeAvailableCapacity ?? 0)
            return DiskStats(volumeName: name, totalBytes: total, freeBytes: free)
        } catch {
            return .empty
        }
    }

    /// Space actually used on the local disk.
    /// Prefers allocated size so iCloud "dataless" placeholders and sparse files
    /// are not counted as if their full logical size were stored on the SSD.
    private func allocatedBytes(_ values: URLResourceValues?) -> Int64 {
        guard let values else { return 0 }
        if let total = values.totalFileAllocatedSize {
            return Int64(total)
        }
        if let allocated = values.fileAllocatedSize {
            return Int64(allocated)
        }
        return Int64(values.fileSize ?? 0)
    }

    private func isSymbolicLink(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isSymbolicLinkKey]))?.isSymbolicLink == true
    }

    /// The item exists, is not itself a symlink, and its resolved location is still inside ~.
    private func isSafeScanTarget(_ url: URL, home: URL, homeResolved: URL, fm: FileManager) -> Bool {
        let standardized = url.standardizedFileURL
        guard standardized.path.hasPrefix(home.standardizedFileURL.path + "/") else { return false }
        guard fm.fileExists(atPath: standardized.path) else { return false }
        if isSymbolicLink(standardized) { return false }
        let resolved = standardized.resolvingSymlinksInPath().standardizedFileURL.path
        let homePath = homeResolved.path
        return resolved.hasPrefix(homePath + "/")
    }

    private struct SizeMeasurement {
        let bytes: Int64
        let lastModified: Date?
        let permissionErrors: Int
        let cancelled: Bool
    }

    private func measureSizeAndModifiedDate(of url: URL, fm: FileManager) -> SizeMeasurement {
        if isSymbolicLink(url) {
            return SizeMeasurement(bytes: 0, lastModified: nil, permissionErrors: 0, cancelled: false)
        }

        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else {
            return SizeMeasurement(bytes: 0, lastModified: nil, permissionErrors: 0, cancelled: false)
        }

        if !isDir.boolValue {
            do {
                let vals = try url.resourceValues(forKeys: Set(Self.sizeKeys))
                if vals.isSymbolicLink == true {
                    return SizeMeasurement(bytes: 0, lastModified: nil, permissionErrors: 0, cancelled: false)
                }
                return SizeMeasurement(
                    bytes: allocatedBytes(vals),
                    lastModified: vals.contentModificationDate,
                    permissionErrors: 0,
                    cancelled: false
                )
            } catch {
                return SizeMeasurement(bytes: 0, lastModified: nil, permissionErrors: 1, cancelled: false)
            }
        }

        var totalBytes: Int64 = 0
        var latestDate: Date? = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        var permErrors = 0
        var cancelled = false

        guard let enumerator = fm.enumerator(
            at: url,
            includingPropertiesForKeys: Self.sizeKeys,
            options: [],
            errorHandler: { _, error in
                let nsError = error as NSError
                if nsError.domain == NSCocoaErrorDomain && nsError.code == NSFileReadNoPermissionError {
                    permErrors += 1
                } else if nsError.domain == NSPOSIXErrorDomain && (nsError.code == Int(EACCES) || nsError.code == Int(EPERM)) {
                    permErrors += 1
                }
                return true
            }
        ) else {
            return SizeMeasurement(bytes: 0, lastModified: latestDate, permissionErrors: 1, cancelled: false)
        }

        for case let fileURL as URL in enumerator {
            if Task.isCancelled {
                cancelled = true
                break
            }
            guard let vals = try? fileURL.resourceValues(forKeys: Set(Self.sizeKeys)) else { continue }
            if vals.isSymbolicLink == true {
                enumerator.skipDescendants()
                continue
            }
            if vals.isRegularFile == true {
                totalBytes += allocatedBytes(vals)
                if let mod = vals.contentModificationDate {
                    if let current = latestDate {
                        if mod > current { latestDate = mod }
                    } else {
                        latestDate = mod
                    }
                }
            }
        }

        return SizeMeasurement(bytes: totalBytes, lastModified: latestDate, permissionErrors: permErrors, cancelled: cancelled)
    }

    private func findNodeModules(
        in rootURL: URL,
        maxDepth: Int,
        fm: FileManager,
        skippedProtected: inout Int
    ) -> [URL] {
        var results: [URL] = []
        let skipNames: Set<String> = [".git", ".build", "DerivedData", "Pods", ".venv", "venv", "__pycache__"]

        func walk(directory: URL, depth: Int) {
            guard depth <= maxDepth, !Task.isCancelled else { return }
            let entries: [URL]
            do {
                entries = try fm.contentsOfDirectory(
                    at: directory,
                    includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey, .isPackageKey],
                    options: [.skipsHiddenFiles]
                )
            } catch {
                skippedProtected += 1
                return
            }

            for entry in entries {
                if Task.isCancelled { return }
                let name = entry.lastPathComponent
                if skipNames.contains(name) { continue }
                guard let vals = try? entry.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey, .isPackageKey]) else {
                    continue
                }
                if vals.isSymbolicLink == true || vals.isDirectory != true || vals.isPackage == true { continue }

                if name == "node_modules" {
                    results.append(entry)
                    continue
                }
                if depth < maxDepth {
                    walk(directory: entry, depth: depth + 1)
                }
            }
        }

        walk(directory: rootURL, depth: 1)
        return results
    }

    private struct LargeFileCandidate {
        let url: URL
        let bytes: Int64
        let lastModified: Date?
    }

    private func findLargePersonalFiles(
        in rootURL: URL,
        maxDepth: Int,
        fm: FileManager,
        skippedProtected: inout Int
    ) -> [LargeFileCandidate] {
        var results: [LargeFileCandidate] = []
        let skipDirs: Set<String> = ["node_modules", ".git", ".build", "Photos Library.photoslibrary", "TV", "Music"]

        func walk(directory: URL, depth: Int) {
            guard depth <= maxDepth, !Task.isCancelled else { return }
            let entries: [URL]
            do {
                entries = try fm.contentsOfDirectory(
                    at: directory,
                    includingPropertiesForKeys: Self.sizeKeys,
                    options: [.skipsHiddenFiles]
                )
            } catch {
                skippedProtected += 1
                return
            }

            for entry in entries {
                if Task.isCancelled { return }
                let name = entry.lastPathComponent
                if skipDirs.contains(name) { continue }
                if name.lowercased().hasSuffix(".icloud") { continue }
                guard let vals = try? entry.resourceValues(forKeys: Set(Self.sizeKeys)) else { continue }

                if vals.isSymbolicLink == true { continue }

                if vals.isRegularFile == true {
                    let ext = entry.pathExtension.lowercased()
                    guard Self.largePersonalExtensions.contains(ext) else { continue }
                    let bytes = allocatedBytes(vals)
                    if bytes >= Self.largeFileMinBytes {
                        results.append(
                            LargeFileCandidate(
                                url: entry,
                                bytes: bytes,
                                lastModified: vals.contentModificationDate
                            )
                        )
                    }
                } else if vals.isDirectory == true && vals.isPackage != true && depth < maxDepth {
                    walk(directory: entry, depth: depth + 1)
                }
            }
        }

        walk(directory: rootURL, depth: 1)
        return results
    }
}
