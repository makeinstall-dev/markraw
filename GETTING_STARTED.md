# Getting Started

Everything you need to install, use, and build Markdown Viewer.

## Table of Contents

- [Download and Install](#download-and-install)
- [Using the App](#using-the-app)
  - [Opening Files](#opening-files)
  - [Opening Folders](#opening-folders)
  - [Navigating Between Files](#navigating-between-files)
  - [Refreshing a File](#refreshing-a-file)
  - [Searching Within a File](#searching-within-a-file)
  - [Following Links](#following-links)
  - [Drag and Drop](#drag-and-drop)
  - [Sidebar Features](#sidebar-features)
  - [QuickLook Preview (Finder)](#quicklook-preview-finder)
  - [Opening from the Terminal](#opening-from-the-terminal)
  - [Command Line Tool (mdv)](#command-line-tool-mdv)
  - [Settings](#settings)
  - [Keyboard Shortcuts](#keyboard-shortcuts)
- [Troubleshooting](#troubleshooting)
  - [macOS blocks the app ("unidentified developer")](#macos-blocks-the-app)
  - ["App is damaged and can't be opened"](#app-is-damaged)
  - [QuickLook preview doesn't work](#quicklook-preview-doesnt-work)
  - [App icon shows as generic](#app-icon-shows-as-generic)
  - [Folders or files not showing up](#folders-or-files-not-showing-up)
  - [mdv command shows "app not found"](#mdv-command-shows-app-not-found)
  - [mdv command shows LSCopyApplicationURLsForBundleIdentifier error](#mdv-command-shows-lscopyapplicationurlsforbundleidentifier-error)
  - [Settings don't update after CLI install/uninstall](#settings-dont-update-after-cli-installuninstall)
  - [Search shortcuts not working](#search-shortcuts-not-working)
- [Building from Source](#building-from-source)
  - [Prerequisites](#prerequisites)
  - [Clone and Build](#clone-and-build)
  - [Build via Command Line](#build-via-command-line)
  - [Running the Built App](#running-the-built-app)
  - [Testing a Clean Install](#testing-a-clean-install)

---

## Download and Install

1. Download the latest `MarkdownViewer.zip` from [GitHub Releases](https://github.com/carlosrberto/markdown-viewer/releases)
2. Unzip the file
3. Drag **Markdown Viewer.app** to your `/Applications` folder
4. **Right-click** the app and select **Open** (see [Troubleshooting](#macos-blocks-the-app) if needed)

> **Requirements:** macOS 13.0 (Ventura) or later.

---

## Using the App

### Opening Files

- **From the app:** `Cmd + O` or **File > Open File...** — select a `.md` file
- **From Finder:** Right-click a `.md` file > **Open With** > **Markdown Viewer**

### Opening Folders

- **From the app:** `Cmd + Shift + O` or **File > Open Folder...** — select a folder
- The sidebar will show all Markdown files in a tree structure, organized by subfolder
- You can open multiple folders — each appears as its own collapsible section

### Navigating Between Files

As you open files, the app keeps a navigation history. Use the **Back** and **Forward** buttons in the toolbar (or `Cmd + [` / `Cmd + ]`) to move through your recently viewed files, just like a web browser.

### Refreshing a File

If you edit a Markdown file externally and want to see the latest version, click the **Refresh** button in the toolbar or press `Cmd + R`. This reloads the currently selected file from disk.

### Searching Within a File

The toolbar includes a **Search in file** field on the right side. Press `Cmd + F` to focus it, then type a query to highlight all matches in the rendered Markdown:

- Matches are highlighted in **yellow**
- The active (first) match is highlighted in **orange** and scrolled into view
- Clear the field (click the X button) or press Escape to remove highlights

### Following Links

- **External links** (`http://`, `https://`, `mailto:`) open in your default browser
- **Local `.md` links** — clicking a relative link to another Markdown file (e.g., `[Guide](./guide.md)`) opens that file directly in the app

### Drag and Drop

Drag any `.md` file or folder directly onto the app window or the sidebar. This works from Finder, the Desktop, or other apps. Only Markdown files (`.md`, `.markdown`, `.mdown`, `.mkd`) and folders are accepted.

### Sidebar Features

- **File filter** — the search field at the top of the sidebar lets you filter files across all open folders by name. Press `Cmd + Shift + F` to focus it.
- **Subfolder file counts** — subfolders display a badge showing the number of Markdown files they contain (counted recursively)
- **Live updates** — when you switch back to Markdown Viewer from another app, the sidebar automatically rescans all open folders for new, renamed, or deleted files
- **Drag and drop** — drop files or folders onto the sidebar to add them
- **Expand/collapse folders** — click the folder name or icon to toggle a folder open or closed
- **Right-click context menu** — right-click a folder in the sidebar for options:
  - **Refresh** — rescan the folder immediately
  - **Remove Folder** — close the folder from the sidebar

### QuickLook Preview (Finder)

After launching Markdown Viewer at least once, you can preview Markdown files in Finder by selecting a `.md` file and pressing **Space**. The rendered Markdown appears in the QuickLook popup — no need to open the full app.

### Opening from the Terminal

You can use the standard macOS `open` command:

```bash
# Open a file
open -a "Markdown Viewer" README.md

# Open a folder
open -a "Markdown Viewer" ~/projects/my-project

# Open multiple files
open -a "Markdown Viewer" file1.md file2.md
```

For a shorter command, install the [mdv command line tool](#command-line-tool-mdv).

### Command Line Tool (mdv)

Markdown Viewer includes an optional `mdv` command line tool that lets you open files and folders directly from the terminal.

**Installing:**
- From the menu bar: **Markdown Viewer > Install Command Line Tool...**
- From Settings: **Settings** (`Cmd + ,`) > **Command Line Tool** section > click **Install**

Installation places the tool at `/usr/local/bin/mdv` and requires an admin password.

**Usage:**
```bash
# Open a file
mdv README.md

# Open a folder
mdv docs/

# Open multiple files and folders
mdv file1.md file2.md docs/

# Launch the app with no arguments
mdv
```

The tool validates that files exist before opening and shows an error message for missing files. If the app itself cannot be found, it prints a helpful message — see [Troubleshooting](#mdv-command-shows-app-not-found).

**Uninstalling:**
Open **Settings** (`Cmd + ,`) > **Command Line Tool** section > click **Uninstall**.

### Settings

Open Settings with `Cmd + ,` or **Markdown Viewer > Settings...**

| Setting | Options | Description |
|---|---|---|
| **App Theme** | Auto, Light, Dark | Controls the window, sidebar, and toolbar appearance |
| **Markdown Theme** | Auto, GitHub Light, GitHub Dark, GitHub Dimmed, Solarized Light, Solarized Dark | Controls the Markdown preview styling |
| **Ignored Folders** | Configurable list | Folder names to skip when scanning (e.g., `node_modules`, `.git`) |
| **Command Line Tool** | Install / Uninstall | Shows whether `mdv` is installed and lets you install or remove it |

The **Auto** option for both themes follows your macOS system appearance.

### Keyboard Shortcuts

| Shortcut | Action |
|---|---|
| `Cmd + O` | Open file |
| `Cmd + Shift + O` | Open folder |
| `Cmd + R` | Refresh current file |
| `Cmd + F` | Focus "Search in file" field |
| `Cmd + Shift + F` | Focus "Filter files" field in the sidebar |
| `Cmd + [` | Navigate back |
| `Cmd + ]` | Navigate forward |
| `Cmd + ,` | Open Settings |
| `Space` (in Finder) | QuickLook preview |

---

## Troubleshooting

### macOS blocks the app

Since the app is not signed with an Apple Developer certificate, macOS Gatekeeper will block it on first launch.

**Fix:**
1. **Right-click** (or Control-click) the app in Finder
2. Select **Open**
3. Click **Open** in the confirmation dialog

You only need to do this once. After that, the app opens normally.

### App is damaged

If you see *"Markdown Viewer.app is damaged and can't be opened"*, macOS has quarantined the downloaded file.

**Fix:**
```bash
xattr -cr /Applications/Markdown\ Viewer.app
```

Then open the app normally.

### QuickLook preview doesn't work

The QuickLook extension registers automatically when you first launch the app. If pressing Space in Finder doesn't show a Markdown preview:

1. Make sure you've launched Markdown Viewer at least once
2. Reset the QuickLook daemon:
   ```bash
   qlmanage -r
   ```
3. If it still doesn't work, try logging out and back in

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

- **Check the ignored folders list** — go to **Settings** (`Cmd + ,`) and check the **Ignored Folders** section. Files inside ignored folders are skipped.
- **File extensions** — only `.md`, `.markdown`, `.mdown`, and `.mkd` files are recognized.
- **Permissions** — the app needs read access to the folder. If you opened a folder from a restricted location, macOS may have blocked access.

### mdv command shows "app not found"

The `mdv` CLI tool uses `open -a` to launch Markdown Viewer. If you see an "app not found" error, the app must be launched at least once so macOS registers it in its application database.

**Fix:** Open Markdown Viewer manually (double-click the `.app` or use Spotlight), then try the `mdv` command again.

### mdv command shows LSCopyApplicationURLsForBundleIdentifier error

If you see `LSCopyApplicationURLsForBundleIdentifier() failed`, you are using an older version of the CLI tool that relied on a bundle identifier to launch the app.

**Fix:** Re-install the CLI tool from **Settings** (`Cmd + ,`) > **Command Line Tool** > click **Uninstall**, then click **Install**. The updated tool uses `open -a` with the app name instead.

### Settings don't update after CLI install/uninstall

The Settings window now auto-updates the Command Line Tool section immediately after installing or uninstalling. If you are running an older build where the status does not refresh, close and reopen Settings to see the updated state.

### Search shortcuts not working

`Cmd + F` (Search in file) and `Cmd + Shift + F` (Filter files in sidebar) require the app window to be focused.

**Fix:** Click on the Markdown Viewer window to bring it to the foreground, then try the shortcut again.

---

## Building from Source

### Prerequisites

- **macOS 13.0+** (Ventura or later)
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

```bash
# Clone the repository
git clone https://github.com/carlosrberto/markdown-viewer.git
cd markdown-viewer

# Generate the Xcode project
xcodegen generate

# Open in Xcode
open MarkdownViewer.xcodeproj
```

In Xcode:
1. Make sure the **MarkdownViewer** scheme is selected (top center, next to the play button)
2. Press `Cmd + R` to build and run

### Build via Command Line

If you prefer not to use the Xcode GUI:

```bash
# Generate the project
xcodegen generate

# Build (Debug)
xcodebuild -project MarkdownViewer.xcodeproj \
  -scheme MarkdownViewer \
  -configuration Debug \
  build

# Build (Release — optimized, smaller binary)
xcodebuild -project MarkdownViewer.xcodeproj \
  -scheme MarkdownViewer \
  -configuration Release \
  build
```

### Running the Built App

After building, the app is located in Xcode's DerivedData directory:

```bash
# Debug build
open ~/Library/Developer/Xcode/DerivedData/MarkdownViewer-*/Build/Products/Debug/MarkdownViewer.app

# Release build
open ~/Library/Developer/Xcode/DerivedData/MarkdownViewer-*/Build/Products/Release/MarkdownViewer.app
```

To install it permanently:
```bash
cp -R ~/Library/Developer/Xcode/DerivedData/MarkdownViewer-*/Build/Products/Release/MarkdownViewer.app "/Applications/Markdown Viewer.app"
```

### Testing a Clean Install

When distributing the app, it helps to verify the install experience as a new user would see it. You can't fully simulate this on your development machine (macOS caches app registrations, icons, QuickLook extensions, etc.), but here are your options:

**Option 1: Test on another Mac (best)**

The most reliable test. Send the zip to another Mac (AirDrop, Slack, email) and go through the full install:

1. Build the release zip:
   ```bash
   make dist
   ```
2. Send `MarkdownViewer.zip` to the other Mac
3. Verify: unzip, right-click > Open (Gatekeeper prompt), app icon, QuickLook (press Space on a `.md` file), drag and drop, CLI install from Settings

The release zip is a Universal binary (ARM + Intel), so it works on both Apple Silicon and Intel Macs.

**Option 2: Test locally with cache clearing**

Not as thorough, but catches most issues:

1. Uninstall the CLI tool (Settings > Command Line Tool > Uninstall)
2. Remove the app from `/Applications` if previously copied there
3. Clear caches:
   ```bash
   make clean
   make icon-cache-clear
   make ql-reset
   ```
4. Test from the release zip:
   ```bash
   make dist
   cd /tmp
   unzip -o ~/projects/markdown-viewer/MarkdownViewer.zip
   open MarkdownViewer.app
   ```

**Option 3: Use a macOS virtual machine**

For a truly clean environment without another physical Mac:

- **VirtualBuddy** (free) — easiest way to run a macOS VM on Apple Silicon. Download a fresh macOS image in a few clicks.
- **UTM** (free) — more powerful, supports macOS VMs on Apple Silicon.

Both let you create a clean macOS install where you can test Gatekeeper warnings, QuickLook registration, and icon rendering from scratch.

**What to verify in a clean install:**

- [ ] App opens after right-click > Open (Gatekeeper approval)
- [ ] App icon shows correctly in Dock and Finder
- [ ] Opening a `.md` file works (drag and drop or File > Open)
- [ ] Opening a folder shows the sidebar tree
- [ ] QuickLook works (select `.md` in Finder, press Space) — requires launching the app once first
- [ ] Dark mode and theme switching work
- [ ] CLI tool installs from Settings and `mdv` command works
