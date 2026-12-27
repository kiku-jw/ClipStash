<p align="center">
  <img src="assets/icon.png" alt="ClipStash" width="128" height="128">
</p>

<h1 align="center">ClipStash Pro</h1>

<p align="center">
  <strong>Search your Mac clipboard history and save selected clips as Markdown.</strong>
</p>

<p align="center">
  <a href="https://apps.apple.com/app/apple-store/id6756281955?pt=129302835&amp;ct=github-clipstash&amp;mt=8">Get it free on the Mac App Store</a> ·
  <a href="https://kikuai.dev/clipstash/notes/">Try a sample note</a> ·
  <a href="#export-files-for-later-use">Export instructions</a>
</p>

<p align="center">
  <a href="https://kikuai.dev/apps/clipstash/"><img src="https://kikuai.dev/media/apps/clipstash-screen2.jpg" width="640" alt="Searching for design in the Mac menu bar finds a link copied earlier."></a>
</p>

## Save the quotes you need

Copy a few passages while researching an article. Search the history from the menu bar, check the passages you want to keep, then export the selection as a Markdown file. Your other clips stay out of the note.

Open the [browser example](https://kikuai.dev/clipstash/notes/) and select **Try an example**. Move one passage up or uncheck it to see the note change. **Save .md** puts each label in a heading and each excerpt in a code block. That keeps text like `**bold**` visible exactly as copied. For a plain text file, choose **Save .txt**.

The example only uses text you enter in this tab. It cannot read your Mac clipboard history. Save your note before closing the tab or changing languages.

[Deutsch](https://kikuai.dev/clipstash/notes/de/) · [Français](https://kikuai.dev/clipstash/notes/fr/) · [Українська](https://kikuai.dev/clipstash/notes/uk/) · [日本語](https://kikuai.dev/clipstash/notes/ja/)

The Mac app requires macOS 14 or later. History stays on this Mac. The app sandbox has no network client or server entitlement.

### Key Features

| Feature | Description |
|---------|-------------|
| **Local History** | Keep and search copied text and images on your Mac |
| **Markdown Export** | Export selected history to files in a folder you choose |
| **App Exclusions** | Skip configured applications and recognized sensitive clipboard types |
| **Pin & Organize** | Pin frequently used clips and filter by source app |
| **Image Support** | Capture, preview, and optionally export image files with their paths in Markdown |

Application attribution follows the observed foreground app. Exclusions and
sensitive-type checks are safeguards, not a guarantee that every password or
sensitive copy can be identified. Review stored content and exports before
sharing them.

## Choosing a Clipboard Manager

[Maccy](https://github.com/p0deje/Maccy),
[CopyQ](https://hluk.github.io/CopyQ/), and
[PasteBar](https://github.com/PasteBar/PasteBarApp) are alternatives worth checking
against your own workflow. Their export formats, licenses, and current prices
should be checked in their official documentation.

ClipStash's export produces local Markdown or plain text. With image export
enabled, it also copies images and lists their relative paths in Markdown. A
portable folder on disk does not establish that another application will import
its images or preserve every reference.

---

## Installation

### App Store (Recommended)

[![Download on the App Store](https://developer.apple.com/assets/elements/badges/download-on-the-app-store.svg)](https://apps.apple.com/app/apple-store/id6756281955?pt=129302835&ct=github-clipstash&mt=8)

### Current source

The [Mac App Store](https://apps.apple.com/app/id6756281955) currently offers **ClipStash Pro 1.0.2**. Check the clips you want to keep and export them to a folder you choose. Search accepts quotation marks.

[Download the Mac source ZIP](https://github.com/kiku-jw/ClipStash/archive/refs/tags/source-2026.12.27.zip) to build the current code in Xcode. The December 27 source snapshot also includes Quick History and additional interface languages. The mobile app is a separate project.

### Older GitHub Releases

The [v0.1.0 GitHub ZIP](https://github.com/kiku-jw/ClipStash/releases/tag/v0.1.0) is a historical Apple-silicon-only build. It is ad-hoc signed, not a notarized release. If Finder says the app is damaged or incomplete, use the [Mac App Store build](https://apps.apple.com/app/apple-store/id6756281955?pt=129302835&ct=github-clipstash&mt=8) instead of following the quarantine-removal instructions bundled with the old ZIP. To run from source, use the Xcode steps below.


### Build from Source

```bash
git clone https://github.com/kiku-jw/ClipStash.git
cd ClipStash
open ClipStash.xcodeproj
# Build with ⌘B, Run with ⌘R
```

### Launch at Login

1. Move `ClipStash.app` to `/Applications`
2. Open Settings → Enable "Launch at Login"

> Note: Launch at login requires the app to be in `/Applications` (macOS restriction).

---

## Usage

### Using the keyboard

**In the App Store build (1.0.2)**, click the clipboard in the menu bar. Use the arrow keys to select a clip and press Return to copy it. Double-click for details, or right-click a row to pin or delete it.

**In the current source build**, you can also turn on **Settings → General → Quick History**. Press `⌃⌥⌘V` (Control–Option–Command–V) while writing, type part of an earlier clip and press Return. ClipStash copies the selected result, or the first match if you haven't selected a row. You can also click a clip to copy it. Use `⌘V` to paste. Escape closes the panel without copying.

Quick History starts off. If another app has reserved the shortcut, the switch stays off and you can try again after freeing it. The old Global Hotkey setting doesn't activate this shortcut. In the history view, use `⌘F` to focus the search field and `⌘P` to pin or unpin the selected clip.

### Export Files for Later Use

**For individual clips**, open the menu bar window and narrow the list first. Click the checklist button (Select Clips for Export). Check the entries you want, choose **Export Selected** and pick a destination folder. The app writes Markdown and reveals the export in Finder.

**For a group**, open **Settings → Export**. Choose a scope such as Today, Pinned Only or Selected Apps. Pick **Markdown** or **Plain Text**, review the image options and click **Export Now**.

Large exports auto-split at a target of **~400K words**. This is ClipStash's
chunking setting; acceptance by another tool depends on that tool's current
limits and supported formats. NotebookLM ingestion has not been qualified here.
Image paths in Markdown refer to local files; images are not automatically uploaded.
Exported files are not encrypted; review them before sending them to any external
service.

## Settings

| Setting | Default | Description |
|---------|---------|-------------|
| History Limit | 500 | Max items to keep (100-50000) |
| Text Max Size | 500 KB | Skip text larger than this |
| Image Max Size | 10 MB | Skip images larger than this |
| Save Images | On | Also capture images |
| Deduplication | On | Skip duplicate content |
| Byte Preserve | Off | Keep exact whitespace |

### Ignore List

Add app bundle IDs to exclude from capture (e.g., `com.1password.1password`).

## Privacy

- **Network Sandbox**: App entitlements do not enable network client or server access
- **No Telemetry**: Zero analytics or tracking
- **Local Storage**: All data in `~/Library/Application Support/ClipStash`
- **Sensitive Content**: Automatically skips concealed/transient clipboard items
- **Pinning**: Keeps an item available; pinning does not encrypt its content

### Sensitive Content Detection

ClipStash respects macOS clipboard indicators:
- `org.nspasteboard.ConcealedType` — password managers
- `org.nspasteboard.TransientType` — temporary data

## Architecture

```
ClipStash/
├── App/           # Entry point, AppDelegate
├── Core/          # Business logic
│   ├── ClipboardMonitor.swift
│   ├── StorageManager.swift
│   └── ExportService.swift
├── UI/            # SwiftUI views
└── Utils/         # Helpers
```

### Why Polling?

macOS doesn't provide clipboard change notifications. We poll `NSPasteboard.changeCount` every 300ms with debounce — same approach used by established clipboard managers. This uses negligible CPU.

## FAQ

**Q: Why not use NSPasteboard notifications?**
A: macOS doesn't provide them. Polling is the only reliable method.

**Q: How do I exclude an app?**
A: Settings → Ignore List → Add bundle ID (e.g., `com.apple.keychainaccess`).

**Q: Where is data stored?**
A: `~/Library/Application Support/ClipStash/clipstash.db`

**Q: How to fully uninstall?**
A: Delete app + `rm -rf ~/Library/Application\ Support/ClipStash`

## Documentation

[Website](https://kikuai.dev/apps/clipstash/) · [Releases](https://github.com/kiku-jw/ClipStash/releases)

- [Getting Started](https://github.com/kiku-jw/ClipStash/wiki/Getting-Started) — Installation & first steps
- [Configuration](https://github.com/kiku-jw/ClipStash/wiki/Configuration) — All settings explained
- [Privacy & Security](https://github.com/kiku-jw/ClipStash/wiki/Privacy-and-Security) — How data stays private
- [FAQ](https://github.com/kiku-jw/ClipStash/wiki/FAQ) — Common questions
- [Troubleshooting](https://github.com/kiku-jw/ClipStash/wiki/Troubleshooting) — Fix common issues
- [Comparison](https://github.com/kiku-jw/ClipStash/wiki/Comparison) — vs Maccy, CopyQ, PasteBar

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).

## Follow the work

Project notes and new tools: [Telegram](https://t.me/kiku_ai) ·
[LinkedIn](https://www.linkedin.com/in/kiku-jw/) ·
[KikuAI](https://kikuai.dev/)

## License

AGPL-3.0. Copyright (c) 2025 KikuAI Lab

<!-- author-links:start -->
<p align="center">
  <a href="https://kikuai.dev/"><img src="https://img.shields.io/badge/Website-kikuai.dev-111827?style=for-the-badge&logo=safari&logoColor=white" alt="KikuAI website"></a>
  <a href="https://t.me/kiku_ai"><img src="https://img.shields.io/badge/Telegram-%40kiku__ai-26A5E4?style=for-the-badge&logo=telegram&logoColor=white" alt="Telegram @kiku_ai"></a>
  <a href="https://github.com/kiku-jw"><img src="https://img.shields.io/badge/GitHub-%40kiku--jw-181717?style=for-the-badge&logo=github&logoColor=white" alt="GitHub @kiku-jw"></a>
</p>
<p align="center">
  <sub>Follow new projects and updates from <a href="https://github.com/kiku-jw">@kiku-jw</a>.</sub>
</p>
<!-- author-links:end -->
