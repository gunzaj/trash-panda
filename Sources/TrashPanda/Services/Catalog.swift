import Foundation

/// Describes one known cache, tool, or build folder inside the user's home directory (~).
struct CatalogRule: Sendable {
    let id: String
    /// Path relative to the user's home directory (e.g. "Library/Caches/Homebrew").
    let relativePath: String
    let title: String
    let oneLineSummary: String
    let whatIsThis: String
    let whatHappensIfDeleted: String
    let safety: SafetyLevel
    let category: ItemCategory
    let systemImage: String
    /// Minimum size in bytes before surfacing this item (keeps the list clean).
    let minimumBytes: Int64
    let extraNote: String?
    /// False for guided-cleanup items that TrashPanda must never move to Trash (Docker Desktop disk).
    let allowsTrash: Bool
    /// Terminal command offered with a Copy button for guided cleanup.
    let guidedCommand: String?

    init(
        id: String,
        relativePath: String,
        title: String,
        oneLineSummary: String,
        whatIsThis: String,
        whatHappensIfDeleted: String,
        safety: SafetyLevel,
        category: ItemCategory,
        systemImage: String,
        minimumBytes: Int64 = 10 * 1_000_000,
        extraNote: String? = nil,
        allowsTrash: Bool = true,
        guidedCommand: String? = nil
    ) {
        self.id = id
        self.relativePath = relativePath
        self.title = title
        self.oneLineSummary = oneLineSummary
        self.whatIsThis = whatIsThis
        self.whatHappensIfDeleted = whatHappensIfDeleted
        self.safety = safety
        self.category = category
        self.systemImage = systemImage
        self.minimumBytes = minimumBytes
        self.extraNote = extraNote
        self.allowsTrash = allowsTrash
        self.guidedCommand = guidedCommand
    }
}

enum Catalog {
    /// Apple system-critical caches inside ~/Library/Caches that TrashPanda never touches.
    static let protectedCacheFolderNames: Set<String> = [
        "com.apple.nsurlsessiond",
        "CloudKit",
        "com.apple.CloudKit",
        "com.apple.HomeKit",
        "com.apple.iCloudHelper",
        "com.apple.bird",
        "com.apple.Safari",
        "com.apple.SafariSafeBrowsing",
        "com.apple.helpd",
        "com.apple.proactive.eventtracker",
        "com.apple.akd",
        "com.apple.amsaccountsd",
        "com.apple.accountsd",
        "com.apple.passd",
        "com.apple.security.cloudkeychainproxy3",
        "com.apple.spotlight",
        "com.apple.Spotlight",
        "com.apple.metadata.SpotlightNetHelper",
        "com.apple.findmy.findmylocateagent",
        "com.apple.icdd",
        "com.apple.containermanagerd",
        "FamilyCircle",
        "GeoServices",
        "PassKit",
        "com.gunzaj.trashpanda",
        "com.gunzaj.leanmac"
    ]

    /// True for any cache folder TrashPanda must never suggest: every Apple cache (com.apple.*),
    /// Apple's non-prefixed system caches, and TrashPanda's own cache.
    static func isProtectedCacheFolder(_ folderName: String) -> Bool {
        let lower = folderName.lowercased()
        if lower.hasPrefix("com.apple.") || lower.hasPrefix("com.gunzaj.trashpanda") || lower.hasPrefix("com.gunzaj.leanmac") {
            return true
        }
        if protectedCacheFolderNames.contains(folderName) {
            return true
        }
        return protectedCacheFolderNames.contains { $0.lowercased() == lower }
    }

    /// Cache folders inside ~/Library/Caches that already have dedicated plain-English entries below,
    /// so the generic per-app cache scanner skips them to prevent duplicates.
    static let dedicatedLibraryCacheNames: Set<String> = [
        "Homebrew",
        "Yarn",
        "pip",
        "go-build",
        "CocoaPods",
        "org.swift.swiftpm",
        "ms-playwright"
    ]

    /// Known developer, AI tool, and system locations — every single one written in calm, plain English.
    static let rules: [CatalogRule] = [
        // MARK: - Safe: Developer & AI Tool Caches (rebuild automatically)

        CatalogRule(
            id: "xcode-derived-data",
            relativePath: "Library/Developer/Xcode/DerivedData",
            title: "Xcode Temporary Build Files",
            oneLineSummary: "Scratch files Xcode creates while compiling apps.",
            whatIsThis: "When you build or preview Mac and iOS apps in Xcode, it saves temporary compiled pieces here so the next build runs faster. Old projects leave files behind long after you stop working on them.",
            whatHappensIfDeleted: "Nothing breaks — Xcode simply rebuilds the temporary files the next time you open and build a project (that first build may take an extra minute).",
            safety: .safe,
            category: .devCache,
            systemImage: "hammer.fill",
            minimumBytes: 20 * 1_000_000
        ),
        CatalogRule(
            id: "xcode-coresimulator-caches",
            relativePath: "Library/Developer/CoreSimulator/Caches",
            title: "iPhone Simulator Temporary Caches",
            oneLineSummary: "Cached system images used to speed up iPhone simulators.",
            whatIsThis: "Apple's iOS Simulator saves pre-warmed cache files here so virtual iPhones boot faster during app testing.",
            whatHappensIfDeleted: "Your simulator apps and setups stay intact — macOS recreates these cache files automatically the next time you launch a simulator.",
            safety: .safe,
            category: .devCache,
            systemImage: "iphone.gen3",
            minimumBytes: 20 * 1_000_000
        ),
        CatalogRule(
            id: "xcode-ios-device-support",
            relativePath: "Library/Developer/Xcode/iOS DeviceSupport",
            title: "Old iPhone Debug Symbols",
            oneLineSummary: "Debug files saved for older iOS versions you plugged into this Mac.",
            whatIsThis: "Every time you connect an iPhone with a new iOS version to Xcode, it copies large debug symbol files here so it can inspect crash logs.",
            whatHappensIfDeleted: "Completely safe — if you ever plug that iPhone into Xcode again, Xcode downloads or copies the symbols automatically.",
            safety: .safe,
            category: .devCache,
            systemImage: "iphone.and.arrow.forward",
            minimumBytes: 20 * 1_000_000
        ),
        CatalogRule(
            id: "homebrew-cache",
            relativePath: "Library/Caches/Homebrew",
            title: "Homebrew Download Cache",
            oneLineSummary: "Leftover installer packages downloaded by Homebrew.",
            whatIsThis: "Homebrew (the Mac command-line app installer) keeps a copy of every package archive it downloads so reinstalls don't have to download again.",
            whatHappensIfDeleted: "Every app and tool you installed with Homebrew keeps working normally. If you ever reinstall one later, Homebrew just downloads a fresh copy.",
            safety: .safe,
            category: .devCache,
            systemImage: "shippingbox.fill",
            minimumBytes: 15 * 1_000_000
        ),
        CatalogRule(
            id: "npm-cache",
            relativePath: ".npm",
            title: "npm Package Download Cache",
            oneLineSummary: "Saved copies of JavaScript packages downloaded by npm.",
            whatIsThis: "When you install JavaScript libraries with npm, it keeps a local backup copy of every downloaded package here to speed up future installs.",
            whatHappensIfDeleted: "None of your projects are affected. The next time you run 'npm install', npm simply downloads whatever it needs from the internet.",
            safety: .safe,
            category: .devCache,
            systemImage: "cube.box.fill",
            minimumBytes: 15 * 1_000_000
        ),
        CatalogRule(
            id: "pnpm-store",
            relativePath: "Library/pnpm/store",
            title: "pnpm Package Store Cache",
            oneLineSummary: "Shared local cache of JavaScript packages installed via pnpm.",
            whatIsThis: "pnpm stores downloaded JavaScript packages in one central folder on your Mac so different projects can share them without downloading twice.",
            whatHappensIfDeleted: "Existing projects keep working (macOS keeps their linked files intact), and any future 'pnpm install' will simply re-download packages as needed.",
            safety: .safe,
            category: .devCache,
            systemImage: "cube.box.fill",
            minimumBytes: 20 * 1_000_000
        ),
        CatalogRule(
            id: "yarn-cache",
            relativePath: "Library/Caches/Yarn",
            title: "Yarn Package Download Cache",
            oneLineSummary: "Saved copies of JavaScript packages downloaded by Yarn.",
            whatIsThis: "Yarn keeps a local copy of every JavaScript library it downloads so future installs are faster.",
            whatHappensIfDeleted: "Your projects keep running normally. Yarn will automatically download fresh copies if you install new packages later.",
            safety: .safe,
            category: .devCache,
            systemImage: "cube.box.fill",
            minimumBytes: 15 * 1_000_000
        ),
        CatalogRule(
            id: "bun-cache",
            relativePath: ".bun/install/cache",
            title: "Bun Package Download Cache",
            oneLineSummary: "Saved copies of JavaScript packages downloaded by Bun.",
            whatIsThis: "The Bun JavaScript runtime caches downloaded packages here so future project installs finish almost instantly.",
            whatHappensIfDeleted: "Nothing breaks — Bun simply downloads packages again the next time you run 'bun install'.",
            safety: .safe,
            category: .devCache,
            systemImage: "bolt.fill",
            minimumBytes: 15 * 1_000_000
        ),
        CatalogRule(
            id: "pip-cache",
            relativePath: "Library/Caches/pip",
            title: "Python (pip) Download Cache",
            oneLineSummary: "Saved copies of Python libraries downloaded by pip.",
            whatIsThis: "Whenever you install a Python tool or library with pip, it saves the downloaded archive here so reinstalls are quicker.",
            whatHappensIfDeleted: "All your installed Python tools keep working. If you install a library again later, pip downloads it automatically.",
            safety: .safe,
            category: .devCache,
            systemImage: "terminal.fill",
            minimumBytes: 15 * 1_000_000
        ),
        CatalogRule(
            id: "uv-cache",
            relativePath: ".cache/uv",
            title: "Python (uv) Package Cache",
            oneLineSummary: "Cached Python packages and wheels downloaded by uv.",
            whatIsThis: "uv (a fast Python package manager) keeps copies of downloaded Python packages here so creating new environments is almost instant.",
            whatHappensIfDeleted: "Your existing Python environments keep working. uv will re-download packages automatically next time you create or update one.",
            safety: .safe,
            category: .devCache,
            systemImage: "terminal.fill",
            minimumBytes: 15 * 1_000_000
        ),
        CatalogRule(
            id: "cargo-cache",
            relativePath: ".cargo/registry/cache",
            title: "Rust (Cargo) Package Cache",
            oneLineSummary: "Downloaded source archives for Rust libraries.",
            whatIsThis: "Rust's package manager (Cargo) saves compressed copies of every Rust library ('crate') it downloads so builds don't need to re-fetch them.",
            whatHappensIfDeleted: "Safe to remove — Cargo automatically downloads any needed crates again the next time you build a Rust project.",
            safety: .safe,
            category: .devCache,
            systemImage: "gearshape.2.fill",
            minimumBytes: 15 * 1_000_000
        ),
        CatalogRule(
            id: "go-build-cache",
            relativePath: "Library/Caches/go-build",
            title: "Go Build Cache",
            oneLineSummary: "Temporary compiled files created by the Go compiler.",
            whatIsThis: "The Go programming language stores pre-compiled build pieces here so subsequent builds finish faster.",
            whatHappensIfDeleted: "Nothing breaks — Go automatically rebuilds what it needs the next time you compile a Go program.",
            safety: .safe,
            category: .devCache,
            systemImage: "chevron.left.forwardslash.chevron.right",
            minimumBytes: 15 * 1_000_000
        ),
        CatalogRule(
            id: "go-mod-cache",
            relativePath: "go/pkg/mod/cache",
            title: "Go Module Download Cache",
            oneLineSummary: "Saved copies of Go libraries downloaded from the internet.",
            whatIsThis: "Go saves downloaded third-party library archives here so multiple Go projects can reuse them.",
            whatHappensIfDeleted: "Completely safe — Go downloads any needed modules again automatically when you build a project.",
            safety: .safe,
            category: .devCache,
            systemImage: "chevron.left.forwardslash.chevron.right",
            minimumBytes: 15 * 1_000_000
        ),
        CatalogRule(
            id: "gradle-caches",
            relativePath: ".gradle/caches",
            title: "Gradle Build & Library Cache",
            oneLineSummary: "Cached Java/Android build files and downloaded libraries.",
            whatIsThis: "Gradle (used for Android and Java apps) caches downloaded libraries and build outputs here, which often grows to several gigabytes over time.",
            whatHappensIfDeleted: "Safe to remove — Gradle automatically re-downloads libraries the next time you build a Java or Android project.",
            safety: .safe,
            category: .devCache,
            systemImage: "wrench.and.screwdriver.fill",
            minimumBytes: 20 * 1_000_000
        ),
        CatalogRule(
            id: "maven-repo",
            relativePath: ".m2/repository",
            title: "Maven Library Cache",
            oneLineSummary: "Downloaded Java libraries stored locally by Maven.",
            whatIsThis: "Maven keeps local copies of every Java library your projects have used so it doesn't have to fetch them on every build.",
            whatHappensIfDeleted: "Nothing breaks — Maven downloads the libraries automatically the next time you build a Maven project.",
            safety: .safe,
            category: .devCache,
            systemImage: "wrench.and.screwdriver.fill",
            minimumBytes: 20 * 1_000_000
        ),
        CatalogRule(
            id: "cocoapods-cache",
            relativePath: "Library/Caches/CocoaPods",
            title: "CocoaPods Download Cache",
            oneLineSummary: "Cached iOS/Mac libraries downloaded by CocoaPods.",
            whatIsThis: "CocoaPods saves copies of open-source iOS libraries here to speed up future 'pod install' runs.",
            whatHappensIfDeleted: "Your existing Xcode projects are untouched. CocoaPods simply downloads fresh copies next time you run 'pod install'.",
            safety: .safe,
            category: .devCache,
            systemImage: "shippingbox.fill",
            minimumBytes: 15 * 1_000_000
        ),
        CatalogRule(
            id: "swiftpm-cache",
            relativePath: "Library/Caches/org.swift.swiftpm",
            title: "Swift Package Manager Cache",
            oneLineSummary: "Cached Swift libraries downloaded by Xcode and 'swift build'.",
            whatIsThis: "Swift Package Manager keeps copies of downloaded Swift repositories here so future builds resolve dependencies faster.",
            whatHappensIfDeleted: "Safe to delete — Swift automatically downloads packages again the next time you build a Swift project.",
            safety: .safe,
            category: .devCache,
            systemImage: "swift",
            minimumBytes: 15 * 1_000_000
        ),
        CatalogRule(
            id: "playwright-browsers",
            relativePath: "Library/Caches/ms-playwright",
            title: "Playwright Automated Test Browsers",
            oneLineSummary: "Hidden Chrome, Firefox, and Safari copies used by automated tests and AI agents.",
            whatIsThis: "Playwright downloads its own separate web browsers (often 1 GB+ each) so automated scripts and AI agents can browse pages without touching your main browser.",
            whatHappensIfDeleted: "Your normal browsers and bookmarks are completely untouched. If an app or test needs Playwright later, it downloads a fresh browser automatically.",
            safety: .safe,
            category: .devCache,
            systemImage: "globe",
            minimumBytes: 20 * 1_000_000
        ),
        CatalogRule(
            id: "puppeteer-browsers",
            relativePath: ".cache/puppeteer",
            title: "Puppeteer Automated Test Browsers",
            oneLineSummary: "Hidden Chrome copies downloaded by Puppeteer scripts.",
            whatIsThis: "Puppeteer downloads its own separate Chrome browser binary for running headless website automation and screenshot scripts.",
            whatHappensIfDeleted: "Your regular Chrome browser is completely untouched. Any script that needs Puppeteer will download a fresh copy when you run it.",
            safety: .safe,
            category: .devCache,
            systemImage: "globe",
            minimumBytes: 20 * 1_000_000
        ),
        CatalogRule(
            id: "espressif-dist",
            relativePath: ".espressif/dist",
            title: "ESP-IDF Installer Download Cache",
            oneLineSummary: "Leftover zip/archive files downloaded while installing ESP32 tools.",
            whatIsThis: "When you install Espressif's ESP-IDF firmware tools for ESP32 boards, it saves the original downloaded archive files here even after unpacking them.",
            whatHappensIfDeleted: "Your installed ESP32 toolchains keep working normally — these are only the leftover installer archives.",
            safety: .safe,
            category: .devCache,
            systemImage: "cpu.fill",
            minimumBytes: 15 * 1_000_000
        ),

        // MARK: - Check First: Big Re-downloadable Tools & Models (never auto-selected)

        CatalogRule(
            id: "xcode-archives",
            relativePath: "Library/Developer/Xcode/Archives",
            title: "Xcode App Release Archives",
            oneLineSummary: "Saved builds of apps you packaged for TestFlight or the App Store.",
            whatIsThis: "Each time you archive an app in Xcode for release, Xcode saves the full packaged app and its crash-symbol files here so you can inspect future crash reports.",
            whatHappensIfDeleted: "You won't be able to re-upload or symbolicate crashes for those older archived builds unless you rebuild them from source code.",
            safety: .checkFirst,
            category: .devToolsAndModels,
            systemImage: "archivebox.fill",
            minimumBytes: 30 * 1_000_000
        ),
        CatalogRule(
            id: "xcode-simulator-devices",
            relativePath: "Library/Developer/CoreSimulator/Devices",
            title: "Virtual iPhone & iPad Simulators",
            oneLineSummary: "The simulated iPhones and iPads stored by Xcode, including their installed test apps.",
            whatIsThis: "Every virtual iPhone or iPad you've run in Xcode's Simulator has its own disk image here, complete with test apps, logins, and simulated photos.",
            whatHappensIfDeleted: "Those virtual devices and any test data inside them are moved to Trash. Xcode can create fresh simulators anytime, though you'll need to reinstall test apps in them.",
            safety: .checkFirst,
            category: .devToolsAndModels,
            systemImage: "ipad.and.iphone",
            minimumBytes: 50 * 1_000_000
        ),
        CatalogRule(
            id: "ollama-models",
            relativePath: ".ollama/models",
            title: "Ollama Local AI Models",
            oneLineSummary: "Large AI language models downloaded to run offline on your Mac.",
            whatIsThis: "Ollama stores the multi-gigabyte AI models you downloaded (such as Llama, Qwen, or Mistral) in this folder so they can run locally without internet.",
            whatHappensIfDeleted: "Ollama itself stays installed, but you'll need to re-download any AI model you want to use again (which can take several gigabytes of bandwidth).",
            safety: .checkFirst,
            category: .devToolsAndModels,
            systemImage: "brain.head.profile",
            minimumBytes: 50 * 1_000_000
        ),
        CatalogRule(
            id: "huggingface-models",
            relativePath: ".cache/huggingface/hub",
            title: "Hugging Face Local AI Models",
            oneLineSummary: "Downloaded AI models, voice models, and weights used by Python AI tools.",
            whatIsThis: "Tools like Whisper, local image generators, and Python AI libraries store their large downloaded model files here so they don't re-download every run.",
            whatHappensIfDeleted: "Nothing breaks, but any AI tool that relies on these models will need to download several gigabytes again the next time you run it.",
            safety: .checkFirst,
            category: .devToolsAndModels,
            systemImage: "sparkles",
            minimumBytes: 50 * 1_000_000
        ),
        CatalogRule(
            id: "docker-vms",
            relativePath: "Library/Containers/com.docker.docker/Data/vms",
            title: "Docker Desktop Virtual Disk",
            oneLineSummary: "The single virtual hard drive holding all your Docker containers, images, and volumes.",
            whatIsThis: "Docker Desktop runs Linux inside a lightweight virtual machine on your Mac and stores every Docker image, container, and database volume inside this virtual disk folder.",
            whatHappensIfDeleted: "TrashPanda never moves this disk to Trash, because doing that while Docker is running (or even while it is quit) can wipe every container, image, and database volume at once. Use Docker's own cleanup instead.",
            safety: .checkFirst,
            category: .devToolsAndModels,
            systemImage: "shippingbox.circle.fill",
            minimumBytes: 100 * 1_000_000,
            extraNote: "Guided cleanup: open Terminal, paste 'docker system prune', and press Return while Docker Desktop is running. Docker removes only unused images, stopped containers, and build cache, and tells you how much space it freed before asking you to confirm. Your running containers and saved volumes stay.",
            allowsTrash: false,
            guidedCommand: "docker system prune"
        ),
        CatalogRule(
            id: "espressif-tools",
            relativePath: ".espressif/tools",
            title: "ESP-IDF Firmware Compilers & Toolchains",
            oneLineSummary: "Installed compilers and build tools used to build ESP32 firmware.",
            whatIsThis: "Espressif installs the cross-compilers, Python environment, and flashing tools for your ESP32 boards in this folder.",
            whatHappensIfDeleted: "You won't be able to compile ESP32 firmware until you re-run the ESP-IDF installer script (which re-downloads these tools).",
            safety: .checkFirst,
            category: .devToolsAndModels,
            systemImage: "cpu",
            minimumBytes: 50 * 1_000_000
        )
    ]

    /// Turns a technical bundle identifier inside ~/Library/Caches into a friendly app name.
    static func friendlyAppCacheName(for folderName: String) -> String {
        let knownNames: [String: String] = [
            "Google": "Google Chrome & Google Apps",
            "com.google.Chrome": "Google Chrome",
            "com.brave.Browser": "Brave Browser",
            "company.thebrowser.Browser": "Arc Browser",
            "org.mozilla.firefox": "Firefox",
            "com.microsoft.edgemac": "Microsoft Edge",
            "com.spotify.client": "Spotify",
            "com.tinyspeck.slackmacgap": "Slack",
            "com.hnc.Discord": "Discord",
            "com.figma.Desktop": "Figma",
            "com.todesktop.230313mzl4w4u92": "Cursor",
            "com.microsoft.VSCode": "Visual Studio Code",
            "com.microsoft.VSCode.ShipIt": "VS Code Update Cache",
            "us.zoom.xos": "Zoom",
            "notion.id": "Notion",
            "md.obsidian": "Obsidian",
            "com.linear": "Linear",
            "com.raycast.macos": "Raycast",
            "com.docker.docker": "Docker Desktop",
            "com.anthropic.claudefordesktop": "Claude Desktop",
            "com.openai.chat": "ChatGPT Desktop",
            "com.adobe.AfterEffects": "Adobe After Effects",
            "com.adobe.PremierePro": "Adobe Premiere Pro",
            "com.apple.dt.Xcode": "Xcode",
            "com.apple.Music": "Apple Music",
            "com.apple.podcasts": "Apple Podcasts",
            "com.apple.TV": "Apple TV",
            "com.apple.Preview": "Preview",
            "com.apple.Notes": "Apple Notes"
        ]

        if let mapped = knownNames[folderName] {
            return mapped
        }

        // Convert reverse-DNS names like "com.company.AppName" into "AppName".
        let parts = folderName.split(separator: ".")
        if parts.count >= 3, ["com", "org", "net", "io", "app", "co", "dev"].contains(parts[0].lowercased()) {
            let candidate = String(parts.last ?? Substring(folderName))
            if candidate.count > 2 {
                return candidate
                    .replacingOccurrences(of: "-", with: " ")
                    .replacingOccurrences(of: "_", with: " ")
            }
        }

        return folderName
    }
}
