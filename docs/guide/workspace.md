# Workspace and windows

## Opening Files

- **From the app:** `Cmd + O` or **File > Open File...** — select a `.md` file
- **From Finder:** Right-click a `.md` file > **Open With** > **Markraw**
- **From the terminal:** see [Command line](command-line.md)

## Opening Folders

- **From the app:** `Cmd + Shift + O` or **File > Open Folder...** — select a folder
- The sidebar will show all Markdown files in a tree structure, organized by subfolder
- You can open multiple folders — each appears as its own collapsible section

## Drag and Drop

Drag any `.md` file or folder directly onto the app window or the sidebar. This works from Finder, the Desktop, or other apps. Only Markdown files (`.md`, `.markdown`, `.mdown`, `.mkd`) and folders are accepted.

## Tabs

Files open in tabs, similar to a code editor or web browser:

- **Each tab has its own state** — content, scroll position, and navigation history are preserved per tab
- **Close a tab:** Click the X on the tab, or press `Cmd + W`
- **Switch tabs:** Click a tab, or use `Ctrl + Tab` (next) / `Ctrl + Shift + Tab` (previous)
- **Context menu:** Right-click a tab for Close, Close Others, or Close All

## Multiple Windows

Open a new window with `Cmd + Shift + N` or **File > New Window**. Each window is an **independent workspace** — its own open folders, tabs, selection, and view mode — so you can keep separate projects side by side. Menu commands act on whichever window is focused. (Favorites are shared across all windows.)

## Reopening Windows at Launch

When you quit and relaunch Markraw, it reopens every window that was open, each with its folders, standalone files, tabs, active tab, view mode, and sidebar state. Folders and files that no longer exist are skipped.

Window sizes and positions (windows reopen at the default size), scroll positions, searches, and unsaved changes aren't kept — Markraw asks about unsaved changes when you quit, as before.

If you launch Markraw by opening a file (double-click in Finder, `open -a Markraw`, or `markraw file.md`), the previous windows reopen first and the file opens in the front one.

To start with an empty window every time instead, turn off **Reopen windows and documents at launch** in [Settings → General](settings.md#general).

## Activity Bar

The left edge of the window has a vertical icon strip (activity bar) with three panels:

| Icon | Panel | Description |
|---|---|---|
| Folder | **Explorer** | File tree with filter, sort, and folder trees |
| Magnifying glass | **Search** | Search file contents across all open folders ([Search](search.md#searching-across-files)) |
| Star | **Favorites** | Quick access to your starred files |

Click a panel icon to switch to it. Click the active panel icon again to toggle the sidebar closed/open.

## Sidebar Features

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

Folders the sidebar skips are set in [Settings → General → Ignored Folders](settings.md#general).

## Favorites

Star your most-used files for quick access:

- **Add a favorite:** Right-click a file in the folder tree or the Files list and select **Add to Favorites**, right-click a tab and select **Add to Favorites**, or press `Cmd + D` to toggle the favorite state of the active file (the **File** menu item flips between Add and Remove to Favorites)
- **Remove a favorite:** Right-click and select **Remove from Favorites**, or press `Cmd + D` again
- **Access favorites:** Favorites appear **only** in the dedicated Favorites panel — click the star icon in the activity bar. A favorite stays listed even when its containing folder isn't open, since it's a persistent bookmark.

## Following Links

- **External links** (`http://`, `https://`, `mailto:`) open in your default browser
- **Local `.md` links** — clicking a relative link to another Markdown file (e.g., `[Guide](./guide.md)`) opens that file directly in the app

How images in a document load is covered in [Rendering → Images](rendering.md#images).
