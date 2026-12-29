<p align="center">
  <img src="Resources/AppIcon.png" alt="TrashPanda app icon" width="140" />
</p>

<h1 align="center">TrashPanda</h1>

<p align="center">
  <strong>Plain-English, Trash-safe macOS disk cleaner for developers &amp; everyday Mac users.</strong><br/>
  Native SwiftUI · Zero dependencies · 100% local · Compiles in ~15 seconds without full Xcode.
</p>

---

## Why TrashPanda?

Most Mac cleaners either hide everything behind a scary one-click **"Clean Now"** button or dump cryptic folder paths (`DerivedData`, `~/.cache/uv`, `CoreSimulator`) and expect you to guess what is safe to delete.

**TrashPanda assumes you don't know what a technical folder does—and explains every single item in plain English before anything moves:**

- **Safe Snacks** (green): Temporary caches and build files. Apps recreate them automatically whenever needed. Zero tummy aches.
- **Chewy — Sniff First** (amber): Old `.dmg`/`.pkg` installers, inactive `node_modules`, Xcode archives, simulator devices, local AI models (Ollama / Hugging Face), and ESP-IDF toolchains. Never auto-selected.
- **Not Food** (blue): Your own large videos, screen recordings, and archives (> 250 MB). Hands off—never auto-selected.

Every item includes a **Panda Safety Inspection** panel showing:
1. **What is this?** — jargon-free explanation of what created it.
2. **What happens if I toss it?** — exact consequence of deleting it.
3. **At a glance:** *Breaks apps?* · *Rebuilds itself?* · *Undo in Trash?*

---

## Safety Guarantees

- **Trash-only removal:** Uses macOS `FileManager.default.trashItem` exclusively—never `rm -rf` or permanent deletion. Everything lands in your Mac's Trash so you can fish it right back out anytime.
- **Scoped strictly inside `~`:** Never touches `/System`, `/Library`, or system folders, and automatically skips every `com.apple.*` cache, `CloudKit`, and `GeoServices`.
- **Symlink & iCloud safe:** Measures actual allocated SSD space (`totalFileAllocatedSize`) so cloud-only iCloud files aren't miscounted as local gigabytes, and skips symbolic links during scanning and trashing.
- **Guided Docker cleanup:** Never blindly deletes a live Docker Desktop virtual disk—gives you a one-click copyable `docker system prune` command instead.
- **100% offline & private:** No accounts, no telemetry, no network calls.

---

## Requirements

- **macOS 14 (Sonoma) or later** (Apple Silicon or Intel)
- **Xcode Command Line Tools** (`swift build`) — full 15 GB Xcode is **not** required

---

## Download & Install (DMG — Easiest)

1. Go to the [Releases page](https://github.com/gunzaj/trash-panda/releases/latest) and download **`TrashPanda-v*.dmg`**.
2. Double-click the `.dmg` file and drag **TrashPanda** into **Applications**.
3. **First launch:** Because this free open-source build is ad-hoc signed (no paid Apple Developer notarization), macOS may block it once. Open **System Settings → Privacy & Security**, scroll down, and click **Open Anyway**.

---

## Build from Source (~15 seconds)

1. Clone or download this repository:
   ```bash
   git clone https://github.com/gunzaj/trash-panda.git
   cd trash-panda
   ```
2. Run the build script:
   ```bash
   ./build-app.sh
   ```
3. If macOS prompts to install Command Line Tools, click **Install** (or run `xcode-select --install`), then run `./build-app.sh` again.
4. Type **`y`** when asked to install to `/Applications/TrashPanda.app`—TrashPanda will build, install, and open automatically.

---

## Optional: Deeper Scans (Full Disk Access)

TrashPanda works right out of the box without special permissions. If macOS hides a protected folder inside `~/Library`, TrashPanda skips it quietly and shows an optional link to **System Settings → Privacy & Security → Full Disk Access** if you want to include it.

---

## License

MIT — see [LICENSE](LICENSE).
