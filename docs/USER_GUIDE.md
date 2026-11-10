# User Guide

Everything you need to install, use, and build Markraw.

## Table of Contents

- [Download and Install](#download-and-install)
- [Using the App](#using-the-app)
  - [Opening Files](#opening-files)
  - [Opening Folders](#opening-folders)
  - [Tabs](#tabs)
  - [Multiple Windows](#multiple-windows)
  - [Command Palette](#command-palette)
  - [Editing Files](#editing-files)
  - [Diagrams and Math](#diagrams-and-math)
  - [Alerts](#alerts)
  - [Saving Files](#saving-files)
  - [Exporting to PDF and HTML](#exporting-to-pdf-and-html)
  - [Searching Within a File](#searching-within-a-file)
  - [Searching Across Files](#searching-across-files)
  - [Following Links](#following-links)
  - [Drag and Drop](#drag-and-drop)
  - [Sidebar Features](#sidebar-features)
  - [Activity Bar](#activity-bar)
  - [Favorites](#favorites)
  - [QuickLook Preview (Finder)](#quicklook-preview-finder)
  - [Opening from the Terminal](#opening-from-the-terminal)
  - [Command Line Tool (markraw)](#command-line-tool-markraw)
  - [Settings](#settings)
  - [Keyboard Shortcuts](#keyboard-shortcuts)
- [Troubleshooting](#troubleshooting)
  - [macOS blocks the app ("unidentified developer")](#macos-blocks-the-app)
  - ["App is damaged and can't be opened"](#app-is-damaged)
  - [QuickLook preview doesn't work](#quicklook-preview-doesnt-work)
  - [App icon shows as generic](#app-icon-shows-as-generic)
  - [Folders or files not showing up](#folders-or-files-not-showing-up)
  - [markraw command shows "app not found"](#markraw-command-shows-app-not-found)
  - [markraw command shows LSCopyApplicationURLsForBundleIdentifier error](#markraw-command-shows-lscopyapplicationurlsforbundleidentifier-error)
  - [Settings don't update after CLI install/uninstall](#settings-dont-update-after-cli-installuninstall)
  - [Search shortcuts not working](#search-shortcuts-not-working)
- [Building from Source](#building-from-source)
  - [Prerequisites](#prerequisites)
  - [Clone and Build](#clone-and-build)
  - [Build via Command Line](#build-via-command-line)
  - [Running the Built App](#running-the-built-app)

---

## Download and Install

1. Download the latest `Markraw-<version>.zip` from [GitHub Releases](https://github.com/carlosrberto/markraw-app/releases/latest)
2. Unzip the file
3. Drag **Markraw.app** to your `/Applications` folder
4. On first launch macOS blocks the unsigned app — see [Troubleshooting](#macos-blocks-the-app) to open it

> **Requirements:** macOS 13.3 (Ventura) or later.

---

## Using the App

### Opening Files

- **From the app:** `Cmd + O` or **File > Open File...** — select a `.md` file
- **From Finder:** Right-click a `.md` file > **Open With** > **Markraw**

### Opening Folders

- **From the app:** `Cmd + Shift + O` or **File > Open Folder...** — select a folder
- The sidebar will show all Markdown files in a tree structure, organized by subfolder
- You can open multiple folders — each appears as its own collapsible section

### Tabs

Files open in tabs, similar to a code editor or web browser:

- **Each tab has its own state** — content, scroll position, and navigation history are preserved per tab
- **Close a tab:** Click the X on the tab, or press `Cmd + W`
- **Switch tabs:** Click a tab, or use `Ctrl + Tab` (next) / `Ctrl + Shift + Tab` (previous)
- **Context menu:** Right-click a tab for Close, Close Others, or Close All

### Multiple Windows

Open a new window with `Cmd + Shift + N` or **File > New Window**. Each window is an **independent workspace** — its own open folders, tabs, selection, and view mode — so you can keep separate projects side by side. Menu commands act on whichever window is focused. (Favorites are shared across all windows.)

When you quit and relaunch Markraw, it reopens every window that was open, each with its folders, standalone files, tabs, active tab, view mode, and sidebar state. Folders and files that no longer exist are skipped. Window sizes and positions (windows reopen at the default size), scroll positions, searches, and unsaved changes aren't kept — Markraw asks about unsaved changes when you quit, as before. If you launch Markraw by opening a file (double-click in Finder, `open -a Markraw`, or `markraw file.md`), the previous windows reopen first and the file opens in the front one. To start with an empty window every time instead, turn off **Reopen windows and documents at launch** in Settings → General.

### Command Palette

Press `Cmd + P` to open the command palette — a quick file search overlay that lets you jump to any file across all open folders:

- Type to filter files using fuzzy matching (split your query into words — all must match)
- Use **Up/Down arrows** to navigate the results
- Press **Enter** to open the selected file
- Press **Escape** to dismiss

### Editing Files

Press `Cmd + E` to cycle through view modes:

1. **Preview** — rendered Markdown (default)
2. **Edit** — raw Markdown editor with syntax highlighting
3. **Split** — side-by-side editor and live preview

The editor uses a monospaced font with regex-based syntax highlighting for headings, bold, italic, code, links, lists, and blockquotes. The preview updates live as you type in split mode.

### Diagrams and Math

Markraw renders [Mermaid](https://mermaid.js.org) diagrams and LaTeX math with the same syntax as GitHub — in the preview, split mode, PDF and HTML export, and QuickLook. Everything is bundled, so it works offline.

**Diagrams** — a fenced code block with the `mermaid` language:

````markdown
```mermaid
graph TD
  A[Start] --> B{Works?}
  B -->|Yes| C[Ship it]
```
````

A diagram with a syntax error shows an inline error box with Mermaid's message. Diagrams follow the light/dark Markdown theme.

**Math** (rendered with [KaTeX](https://katex.org)):

| Syntax | Renders as |
|---|---|
| `$E = mc^2$` | inline math |
| `` $`a $ b`$ `` | inline math whose TeX contains a `$` |
| `$$` on its own lines around TeX | a display (centered) equation |
| a ` ```math ` fenced block | a display equation |

So that prices stay text, inline `$…$` follows GitHub's rules: the opening `$` can't be followed by a space, and the closing `$` can't be preceded by a space or followed by a digit. `costs $5 and $10` renders as plain text, and `\$` is always a literal dollar sign. In-file search finds words inside formulas once and skips text inside diagrams.

### Alerts

GitHub's alert blockquotes render as colored callouts with an icon and a title — in the preview, split mode, PDF and HTML export, and QuickLook:

```markdown
> [!NOTE]
> Useful information that users should know, even when skimming.

> [!TIP]
> Helpful advice for doing things better or more easily.

> [!IMPORTANT]
> Key information users need to know to achieve their goal.

> [!WARNING]
> Urgent info that needs immediate user attention to avoid problems.

> [!CAUTION]
> Advises about risks or negative outcomes of certain actions.
```

The rules match GitHub's: the marker must be alone on the first line of the blockquote, its type is case-insensitive (`[!note]` works), and the alert needs some content after it. An unknown type, text after the marker on the same line, or an alert nested inside another blockquote or a list stays a plain blockquote. Titles are shown in English ("Note", "Tip", …), as on GitHub, and the colors follow the light/dark Markdown theme.

### Saving Files

- Press `Cmd + S` to save the current file
- An **unsaved changes indicator** (orange dot) appears in the toolbar when the file has been modified
- When navigating away from an unsaved file, a **confirmation dialog** asks whether to Save, Discard, or Cancel

### Exporting to PDF and HTML

Export the current file from the **File** menu:

- **Export as PDF...** (`Cmd + Option + P`) — renders a clean, paginated PDF, independent of scroll position and in-file search highlights
- **Export as HTML...** — writes a self-contained HTML file with local images embedded as data URIs, so it opens correctly anywhere and prints well from a browser. If the document has diagrams or math, the Mermaid/KaTeX code (and KaTeX's fonts) is embedded too, which adds roughly 3 MB for diagrams and 0.6 MB for math.

Both use the **Export Theme** setting (Settings > Appearance), which either follows your active Markdown theme or pins a specific one.

### Searching Within a File

The toolbar includes a **Search in file** field on the right side (placeholder: `Search in file (⌘ F)`). Press `Cmd + F` to focus it, then type a query to highlight all matches:

- Matches are highlighted in **yellow**
- The active match is highlighted in **orange** and scrolled into view
- A `x / N` counter shows the current position and total matches
- Press **Enter** to jump to the next match, **Shift + Enter** for the previous, or use the chevron-up/down buttons
- Clear the field (click the X button) or press Escape to remove highlights
- Matching ignores case **and accents** — searching `volatil` finds `volátil` and vice versa (this applies to every search in the app: in-file, across files, the sidebar filter, and Quick Open)

`Cmd + F` works in all view modes (preview, edit, and split). In edit and split the search highlights the raw Markdown in the editor; in preview and the preview half of split it highlights the rendered HTML.

### Searching Across Files

Click the **Search** icon in the activity bar (or press `Cmd + Shift + F`, which opens the Search panel and focuses its field) to search file contents across all open folders:

- Type your query to search across all Markdown files
- Results are grouped by file, with matching lines shown as previews
- Each match shows the line number and highlights the matched text
- Click a result to open that file
- Search runs asynchronously with a 300ms debounce, so it responds as you type

### Following Links

- **External links** (`http://`, `https://`, `mailto:`) open in your default browser
- **Local `.md` links** — clicking a relative link to another Markdown file (e.g., `[Guide](./guide.md)`) opens that file directly in the app
- **Remote images** embedded in a document load over `https://` only — plaintext `http://` images are blocked and show a placeholder

### Drag and Drop

Drag any `.md` file or folder directly onto the app window or the sidebar. This works from Finder, the Desktop, or other apps. Only Markdown files (`.md`, `.markdown`, `.mdown`, `.mkd`) and folders are accepted.

### Sidebar Features

- **File filter** — the search field at the top of the sidebar lets you filter files across all open folders by name. Press `Cmd + Option + F` to focus it (its placeholder also shows the shortcut).
- **Sort options** — click the sort icon next to the filter field to change the sort order: Name (A-Z), Name (Z-A), Date (Newest), Date (Oldest)
- **Show all files** — by default the sidebar lists only Markdown files. Use the toggle at the bottom of the Explorer ("Markdown files only" / "Showing all files"), the **View > Show All Files** menu item, or `Cmd + Shift + .` to show every file
- **Subfolder file counts** — subfolders display a badge showing the number of Markdown files they contain (counted recursively)
- **Live updates** — when you switch back to Markraw from another app, the sidebar automatically rescans all open folders for new, renamed, or deleted files
- **Drag and drop** — drop files or folders onto the sidebar to add them
- **Expand/collapse folders** — click the folder name or icon to toggle a folder open or closed
- **Reorder folders** — right-click a folder and use **Move Up** / **Move Down** to nudge it, or **Reorder Folders...** to open a dialog where you can drag the folders into any order. Applies to top-level folders only — files and subfolders always mirror the sort order.
- **Right-click context menu** — right-click a folder in the sidebar for options:
  - **New File... / New Folder...** — create a Markdown file or a subfolder inside it
  - **Rename Folder...** — rename the folder on disk; open tabs in it are re-pointed and favorites under it auto-follow
  - **Delete Folder...** — permanently delete the folder and its contents from disk (open tabs in it are closed, favorites are forgotten)
  - **Move Up / Move Down** — swap the folder with its neighbor in the sidebar
  - **Reorder Folders...** — drag-reorder all top-level folders in a dialog
  - **Refresh** — rescan the folder immediately
  - **Close Folder** — close the folder from the sidebar without touching the files
- **Right-click files** — right-click a file to add or remove it from Favorites, **Rename** it on disk (the active tab is re-pointed), or **Delete** it from disk (the tab is closed)

### Activity Bar

The left edge of the window has a vertical icon strip (activity bar) with three panels:

| Icon | Panel | Description |
|---|---|---|
| Folder | **Explorer** | File tree with filter, sort, and folder trees |
| Magnifying glass | **Search** | Search file contents across all open folders |
| Star | **Favorites** | Quick access to your starred files |

Click a panel icon to switch to it. Click the active panel icon again to toggle the sidebar closed/open.

### Favorites

Star your most-used files for quick access:

- **Add a favorite:** Right-click a file in the folder tree or the Files list and select **Add to Favorites**, right-click a tab and select **Add to Favorites**, or press `Cmd + D` to toggle the favorite state of the active file (the **File** menu item flips between Add and Remove to Favorites)
- **Remove a favorite:** Right-click and select **Remove from Favorites**, or press `Cmd + D` again
- **Access favorites:** Favorites appear **only** in the dedicated Favorites panel — click the star icon in the activity bar. A favorite stays listed even when its containing folder isn't open, since it's a persistent bookmark.

### QuickLook Preview (Finder)

After launching Markraw at least once, you can preview Markdown files in Finder by selecting a `.md` file and pressing **Space**. The rendered Markdown appears in the QuickLook popup — no need to open the full app.

QuickLook previews render **fully offline by design**: remote images are intentionally not loaded (they show a placeholder). Pressing Space on a file you downloaded should never make network requests on your behalf — a document embedding a remote image would otherwise report your IP and the fact that you previewed it (a "tracking pixel"). Local and embedded (`data:`) images render normally; open the file in Markraw itself to see `https://` images.

### Opening from the Terminal

You can use the standard macOS `open` command:

```bash
# Open a file
open -a "Markraw" README.md

# Open a folder
open -a "Markraw" ~/projects/my-project

# Open multiple files
open -a "Markraw" file1.md file2.md
```

For a shorter command, install the [markraw command line tool](#command-line-tool-markraw).

### Command Line Tool (markraw)

Markraw includes an optional `markraw` command line tool that lets you open files and folders directly from the terminal.

**Installing:**
- From the menu bar: **Markraw > Install Command Line Tool...**
- From Settings: **Settings** (`Cmd + ,`) > **General** tab > **Command Line Tool** section > click **Install**

Installation places the tool at `/usr/local/bin/markraw` and requires an admin password.

**Usage:**
```bash
# Open a file
markraw README.md

# Open a folder
markraw docs/

# Open multiple files and folders
markraw file1.md file2.md docs/

# Launch the app with no arguments
markraw
```

The tool validates that files exist before opening and shows an error message for missing files. If the app itself cannot be found, it prints a helpful message — see [Troubleshooting](#markraw-command-shows-app-not-found).

**Uninstalling:**
Open **Settings** (`Cmd + ,`) > **General** tab > **Command Line Tool** section > click **Uninstall**.

### Settings

Open Settings with `Cmd + ,` or **Markraw > Settings...**

Settings are organized into three tabs:

#### Appearance

| Setting | Options | Description |
|---|---|---|
| **App Theme** | Auto, Light, Dark | Controls the window, sidebar, and toolbar appearance |
| **Export Theme** | Match Selected, or a fixed theme | Theme used for PDF and HTML export — either follow the active Markdown theme or pin a specific one |
| **Markdown Theme** | Auto + 22 themes | Controls the Markdown preview styling — GitHub (Light/Dark/Dimmed), Solarized (Light/Dark), Dracula, Nord, One Dark/Light, Monokai, Catppuccin (Latte/Frappé/Macchiato/Mocha), Tokyo Night, Rosé Pine, Gruvbox (Light/Dark), Everforest (Light/Dark), Kanagawa, Ayu (Mirage/Light) |

The **Auto** option for both the app and Markdown theme follows your macOS system appearance.

#### Content

| Setting | Options | Description |
|---|---|---|
| **Editor Font Size** | Slider (9–32 pt) | Base font size for edit mode (default: 13pt) |
| **Preview Font Size** | Slider (11–32 pt) | Base font size for the rendered preview (default: 16pt) |
| **Content Width** | Slider (full width to 1400px) | Maximum width of the rendered Markdown content (default: 980px) |
| **Image Max Width** | Slider (10% to 100%) | Maximum width of images relative to the content area (default: 100%) |

Font sizes can also be changed on the fly with `Cmd + +` / `Cmd + =` (increase), `Cmd + -` (decrease), and `Cmd + 0` (reset). These adjust the **editor** in edit/split modes and the **preview** in preview mode, and are also in the **View** menu.

#### General

| Setting | Options | Description |
|---|---|---|
| **Language** | System Default + 15 languages | The app interface language. Defaults to your macOS system language; pick a specific language to override it. Changing it prompts a restart to take effect. |
| **Reopen windows and documents at launch** | On / Off (default On) | Reopens the windows, folders, and tabs that were open when you quit. Off: every launch starts with one empty window. |
| **Ignored Folders** | Configurable list | Folder names to skip when scanning (e.g., `node_modules`, `.git`) |
| **Command Line Tool** | Install / Uninstall | Shows whether `markraw` is installed and lets you install or remove it |

Markraw is available in English, Portuguese (Brazil), Portuguese (Portugal), Spanish, French, Italian, German, Swedish, Norwegian Bokmål, Polish, Russian, Ukrainian, Simplified Chinese, Traditional Chinese, and Japanese. By default it follows your macOS system language; the **Language** setting lets you choose a specific one.

### Keyboard Shortcuts

| Shortcut | Action |
|---|---|
| `Cmd + N` | New file |
| `Cmd + Shift + N` | New window |
| `Cmd + O` | Open file |
| `Cmd + Shift + O` | Open folder |
| `Cmd + S` | Save file |
| `Cmd + Shift + S` | Save as |
| `Cmd + Option + P` | Export as PDF |
| `Cmd + D` | Toggle favorite (active file) |
| `Cmd + W` | Close tab |
| `Ctrl + Tab` | Next tab |
| `Ctrl + Shift + Tab` | Previous tab |
| `Cmd + E` | Toggle edit mode (preview → edit → split) |
| `Cmd + P` | Go to file (command palette) |
| `Cmd + F` | Find in file (focuses "Search in file"; preview mode only) |
| `Cmd + Shift + F` | Find in all files (opens the Search panel and focuses it) |
| `Cmd + Option + F` | Filter files in the sidebar (opens Explorer and focuses the filter) |
| `Cmd + B` | Toggle sidebar |
| `Cmd + Shift + .` | Show all files in the sidebar |
| `Cmd + Shift + T` | Toggle Table of Contents |
| `Cmd + +` / `Cmd + =` | Increase font size (editor in edit/split, preview in preview) |
| `Cmd + -` | Decrease font size |
| `Cmd + 0` | Reset zoom |
| `Cmd + ,` | Open Settings |
| `Cmd + Shift + Return` | Toggle full screen |
| `Space` (in Finder) | QuickLook preview |

---

## Troubleshooting

### macOS blocks the app

Markraw isn't signed with an Apple Developer ID or notarized, so on first launch macOS Gatekeeper blocks the downloaded copy with a message like *"Apple could not verify 'Markraw' is free of malware…"*. This is expected for an unsigned app and only affects copies downloaded through a browser (which macOS tags with a quarantine flag). Pick either fix below — you only need to do it once.

**Option A — System Settings (no Terminal):**
1. In the warning dialog, click **Done**.
2. Open **System Settings → Privacy & Security** and scroll to the **Security** section.
3. Click **Open Anyway** next to the "Markraw was blocked" message, then authenticate.
4. Launch Markraw again and confirm.

**Option B — Terminal (one command):** remove the quarantine flag, then open the app normally:
```bash
xattr -dr com.apple.quarantine "/Applications/Markraw.app"
```
Adjust the path if the app is elsewhere (e.g. `~/Downloads/Markraw.app`).

> On older macOS you could **right-click → Open**, but macOS 15 (Sequoia) removed that shortcut — use Option A or B.

### App is damaged

If you see *"Markraw.app is damaged and can't be opened"*, macOS has quarantined the downloaded file.

**Fix:**
```bash
xattr -cr "/Applications/Markraw.app"
```

Then open the app normally.

### QuickLook preview doesn't work

Note: remote images never load in QuickLook previews — that's intentional (see the QuickLook section above), not a rendering failure.

The QuickLook extension registers automatically when you first launch the app. If pressing Space in Finder shows the Markdown as **raw text** instead of a rendered preview, macOS is using its built-in text previewer because Markraw isn't yet the handler for `.md` files. Fix it by making Markraw the default app for Markdown:

1. Make sure you've launched Markraw at least once
2. In Finder, right-click any `.md` file → **Open With** → **Other…** (or **Markraw** if listed) → select **Markraw**, check **Always Open With**, and confirm. This makes Markraw the handler for `.md`, so QuickLook uses its preview extension.
3. Reset the QuickLook daemon:
   ```bash
   qlmanage -r
   ```
4. If it still doesn't work, try logging out and back in

You can test QuickLook directly from the terminal:
```bash
qlmanage -p /path/to/file.md
```

### App icon shows as generic

macOS caches app icons aggressively. If you see a generic icon instead of the `.MD` icon:

```bash
sudo rm -rf /Library/Caches/com.apple.iconservices.store
sudo find /private/var/folders -name "com.apple.iconservices" -exec rm -rf {} +
killall Dock
```

Then relaunch the app.

### Folders or files not showing up

If some Markdown files don't appear when you open a folder:

- **Check the ignored folders list** — go to **Settings** (`Cmd + ,`) > **General** tab and check the **Ignored Folders** section. Files inside ignored folders are skipped.
- **File extensions** — only `.md`, `.markdown`, `.mdown`, and `.mkd` files are recognized.
- **Permissions** — the app needs read access to the folder. If you opened a folder from a restricted location, macOS may have blocked access.

### markraw command shows "app not found"

The `markraw` CLI tool uses `open -a` to launch Markraw. If you see an "app not found" error, the app must be launched at least once so macOS registers it in its application database.

**Fix:** Open Markraw manually (double-click the `.app` or use Spotlight), then try the `markraw` command again.

### markraw command shows LSCopyApplicationURLsForBundleIdentifier error

If you see `LSCopyApplicationURLsForBundleIdentifier() failed`, you are using an older version of the CLI tool that relied on a bundle identifier to launch the app.

**Fix:** Re-install the CLI tool from **Settings** (`Cmd + ,`) > **General** tab > **Command Line Tool** > click **Uninstall**, then click **Install**. The updated tool uses `open -a` with the app name instead.

### Settings don't update after CLI install/uninstall

The Settings window now auto-updates the Command Line Tool section immediately after installing or uninstalling. If you are running an older build where the status does not refresh, close and reopen Settings to see the updated state.

### Search shortcuts not working

The search shortcuts — `Cmd + F` (Search in file), `Cmd + Shift + F` (Search in all files), and `Cmd + Option + F` (Filter files in sidebar) — require the app window to be focused.

**Fix:** Click on the Markraw window to bring it to the foreground, then try the shortcut again.

---

## Building from Source

### Prerequisites

- **macOS 13.3+** (Ventura 13.3 or later)
- **Xcode 15+** — install from the [Mac App Store](https://apps.apple.com/app/xcode/id497799835)
- **xcodegen** — install via Homebrew:
  ```bash
  brew install xcodegen
  ```

  If you don't have Homebrew, install it first:
  ```bash
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  ```

### Clone and Build

The simplest path is the project's `Makefile` (run `make help` to list every target):

```bash
# Clone the repository
git clone https://github.com/carlosrberto/markraw-app.git
cd markraw-app

# First-time setup: installs xcodegen, git hooks, and generates the Xcode project
make setup

# Build and run from the terminal
make run

# ...or open in Xcode (then Cmd+R)
make open
```

In Xcode, make sure the **Markraw** scheme is selected (top center, next to the play button), then press `Cmd + R` to build and run.

### Build via Command Line

If you prefer not to use the Xcode GUI, the `Makefile` wraps the common tasks:

```bash
make build          # Build debug
make build-release  # Build universal (arm64 + x86_64) release
make run            # Build + launch from the terminal
make test           # Run the unit test suite
make generate       # Regenerate the Xcode project after editing project.yml
```

Run `make help` to see all targets (versioning, packaging, icon, QuickLook, etc.).

### Installing the Built App

Copy a release build straight into `/Applications`:

```bash
make install
```

Or build a distributable archive / installer:

```bash
make dist   # Markraw-<version>.zip
make dmg    # drag-to-Applications Markraw-<version>.dmg
```
