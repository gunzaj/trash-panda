import Foundation

/// Sample junk for `--demo`. Lets anyone play with the app, and lets CI photograph it, without scanning
/// or moving a single real file: in demo mode the scanner and the cleaner are never called.
enum DemoData {
    /// "TrashPanda Demo.app" carries a flag in its Info.plist, so it's a demo however it is opened.
    static let isEnabled = CommandLine.arguments.contains("--demo")
        || Bundle.main.object(forInfoDictionaryKey: "TrashPandaDemo") as? Bool == true

    private static let mb: Int64 = 1_000_000

    static let disk = DiskStats(volumeName: "Macintosh HD", totalBytes: 494_384 * mb, freeBytes: 61_200 * mb)

    static let items: [CleanupItem] = [
        make("xcode", "Xcode Temporary Build Files", "Half-built app pieces Xcode remakes on its own.", .safe, .devCache, "hammer.fill", 6_420, 3, "Library/Developer/Xcode/DerivedData"),
        make("npm", "npm Package Download Cache", "Copies of JavaScript packages you already installed.", .safe, .devCache, "shippingbox.fill", 2_310, 9, ".npm/_cacache"),
        make("brew", "Homebrew Download Cache", "Installers for tools that are already installed.", .safe, .devCache, "mug.fill", 1_870, 21, "Library/Caches/Homebrew"),
        make("spotify", "Spotify Cache", "Songs saved for quick replay. Streams again when you press play.", .safe, .appCache, "music.note", 1_240, 1, "Library/Caches/com.spotify.client"),
        make("uv", "Python (uv) Package Cache", "Downloaded Python packages, kept in case you need them twice.", .safe, .devCache, "cube.box.fill", 980, 14, ".cache/uv"),
        make("slack", "Slack Cache", "Old images and previews from chats.", .safe, .appCache, "bubble.left.and.bubble.right.fill", 640, 0, "Library/Caches/com.tinyspeck.slackmacgap"),
        make("sim", "iPhone Simulator Temporary Caches", "Leftovers from pretend iPhones.", .safe, .devCache, "iphone", 520, 30, "Library/Developer/CoreSimulator/Caches"),
        make("play", "Playwright Automated Test Browsers", "Spare browsers that robots use for testing.", .safe, .devCache, "globe", 410, 44, "Library/Caches/ms-playwright"),
        make("figma", "Figma Cache", "Previews of design files you opened.", .safe, .appCache, "paintbrush.fill", 260, 2, "Library/Caches/com.figma.Desktop"),
        make("logs", "App Log Files", "Diaries that apps keep and nobody reads.", .safe, .appCache, "doc.text.fill", 130, 1, "Library/Logs"),
        make("zoom", "Zoom Cache", "Temporary files from past calls.", .safe, .appCache, "video.fill", 90, 6, "Library/Caches/us.zoom.xos"),
        make("ollama", "Ollama Local AI Models", "Chatbots stored on your Mac.", .checkFirst, .devToolsAndModels, "brain.head.profile", 14_800, 62, ".ollama/models"),
        make("sims", "Virtual iPhone & iPad Simulators", "Pretend devices for testing apps.", .checkFirst, .devToolsAndModels, "ipad.and.iphone", 8_900, 95, "Library/Developer/CoreSimulator/Devices"),
        make("docker", "Docker Desktop Virtual Disk", "One big file holding everything Docker has.", .checkFirst, .devToolsAndModels, "externaldrive.fill", 7_300, 4, "Library/Containers/com.docker.docker/Data/vms", guided: "docker system prune"),
        make("node", "node_modules in “weekend-app”", "Building blocks for a project you last opened in spring.", .checkFirst, .projectDependencies, "folder.fill.badge.gearshape", 1_450, 240, "Projects/weekend-app/node_modules"),
        make("dmg", "Figma-installer.dmg", "Installer for an app you already have.", .checkFirst, .installers, "opticaldiscdrive.fill", 310, 180, "Downloads/Figma-installer.dmg"),
        make("video", "Screen Recording, team demo.mov", "A video you recorded.", .personal, .personalLargeFiles, "film.fill", 4_600, 51, "Movies/Screen Recording, team demo.mov"),
        make("holiday", "Holiday photos.zip", "An archive you made.", .personal, .personalLargeFiles, "archivebox.fill", 2_950, 330, "Documents/Holiday photos.zip")
    ]

    private static func make(
        _ id: String, _ title: String, _ summary: String, _ safety: SafetyLevel, _ category: ItemCategory,
        _ symbol: String, _ megabytes: Int64, _ daysOld: Int, _ path: String, guided: String? = nil
    ) -> CleanupItem {
        let consequence: String
        switch safety {
        case .safe: consequence = "Nothing breaks. The app makes a new copy the next time it needs one, so the first launch may be a little slower."
        case .checkFirst: consequence = "You'd have to download or set it up again if you still need it. Check when you last used it."
        case .personal: consequence = "It's gone from its folder until you fish it out of the Trash. Only you know if it matters."
        }
        return CleanupItem(
            id: "demo.\(id)", title: title, oneLineSummary: summary,
            whatIsThis: summary, whatHappensIfDeleted: consequence,
            safety: safety, category: category,
            url: FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(path),
            sizeBytes: megabytes * mb,
            lastModified: Calendar.current.date(byAdding: .day, value: -daysOld, to: Date()),
            systemImage: symbol, extraNote: nil, allowsTrash: guided == nil, guidedCommand: guided
        )
    }
}
