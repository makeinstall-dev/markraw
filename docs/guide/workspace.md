# Workspace and windows

Each Markraw window shows the folders and files you've opened in a sidebar, with each open file in its own tab.

## Opening Files

- **In Markraw:** choose **File > Open File...** (`Cmd + O`) and select a Markdown file.
- **In Finder:** right-click a Markdown file and choose **Open With > Markraw**.
- **From Terminal:** see [Command line](command-line.md).

A file you open on its own, outside the folders in the sidebar, is listed in a **Files** section at the top of the sidebar. To take it off that list, right-click it and choose **Remove**: its tab closes too, and the file stays on your disk. If the file has changes you haven't saved, Markraw asks first whether to save them. Closing its tab also takes it off the list.

## Opening Folders

- Choose **File > Open Folder...** (`Cmd + Shift + O`) and select a folder.
- The sidebar lists the Markdown files in that folder and its subfolders, as a tree.
- You can open several folders. Each one gets its own section in the sidebar, which you can expand or collapse.

## Drag and Drop

You can drag a Markdown file or a folder onto the Markraw window or its sidebar, from Finder, the Desktop or another app. Markraw accepts folders and Markdown files (ending in `.md`, `.markdown`, `.mdown` or `.mkd`).

## Tabs

Each file you open gets a tab at the top of the window, as in a web browser:

- Each tab keeps its own content and scroll position.
- **To close a tab,** click the X on the tab or press `Cmd + W`.
- **To switch tabs,** click a tab, or press `Ctrl + Tab` for the next one and `Ctrl + Shift + Tab` for the previous one.
- Right-click a tab for **Close**, **Close Others** and **Close All**.

## Multiple Windows

To open another window, choose **File > New Window** (`Cmd + Shift + N`). Each window has its own folders, tabs, selected file and view mode, so you can keep separate projects side by side. Menu commands act on the window in front. Your favorites are the same in every window.

## Reopening Windows at Launch

When you quit Markraw and open it again, it reopens every window you had open, each with its folders, separately opened files, tabs, selected tab, view mode and sidebar. Folders and files that no longer exist are skipped.

Markraw doesn't keep window sizes and positions (windows reopen at the default size), scroll positions, searches or unsaved changes. If you have unsaved changes when you quit, Markraw asks what to do with them.

If you open Markraw by opening a file (double-clicking it in Finder, or with `open -a Markraw` or `markraw file.md` in Terminal), your previous windows reopen first and the file opens in the front window.

To start with one empty window every time, turn off **Reopen windows and documents at launch** in [Settings > General](settings.md#general).

## Activity Bar

The strip of icons on the left edge of the window is the activity bar. Each icon shows a different panel in the sidebar:

| Icon | Panel | What it shows |
|---|---|---|
| Folder | **Explorer** | Your open folders and files, with a filter and sort options |
| Magnifying glass | **Search** | A search through the text of every file in your open folders ([Search](search.md#searching-across-files)) |
| Star | **Favorites** | The files you've starred |

Click an icon to show its panel. Click the icon of the panel that's already showing to hide or show the sidebar.

## Sidebar Features

- **Filter files:** type in the field at the top of the sidebar to show only the files whose names match, across all open folders. `Cmd + Option + F` moves the cursor to this field; the field's placeholder text shows the shortcut too.
- **Sort:** click the sort button next to the filter field and choose **Name (A → Z)**, **Name (Z → A)**, **Date (Newest)** or **Date (Oldest)**.
- **Show all files:** the sidebar lists only Markdown files at first. To list every file, click **Markdown files only** at the bottom of the Explorer (it changes to **Showing all files**), choose **View > Show All Files**, or press `Cmd + Shift + .`.
- **File counts:** each subfolder shows how many Markdown files it contains, including those in its own subfolders.
- **Updates:** while Markraw is open, the sidebar picks up files that are added, renamed or deleted in your open folders, including changes made in other apps, usually within a second. It also checks again when you switch back to Markraw from another app. Open tabs are updated too; see [When a file changes on disk](editing.md#when-a-file-changes-on-disk).
- **Drag and drop:** drop files or folders onto the sidebar to add them.
- **Expand and collapse:** click a folder's name or icon to open or close it.
- **Reorder folders:** right-click a folder you opened and choose **Move Up** or **Move Down**, or **Reorder Folders...** to drag your folders into any order in a dialog. This works for the folders you opened, not for subfolders or files, which always follow the sort order.
- **Folder menu:** right-click a folder in the sidebar for these commands:
  - **New File...** and **New Folder...** create a Markdown file or a subfolder inside it.
  - **Rename Folder...** renames the folder on disk. Open tabs and favorites inside it follow the new name.
  - **Delete Folder...** permanently deletes the folder and everything in it from your disk. Its open tabs close and its favorites are removed.
  - **Move Up** and **Move Down** swap the folder with the one above or below it in the sidebar.
  - **Reorder Folders...** opens a dialog where you drag your folders into any order.
  - **Refresh** checks the folder for changes right away.
  - **Close Folder** removes the folder from the sidebar and leaves its files alone.

  **Move Up**, **Move Down**, **Reorder Folders...**, **Refresh** and **Close Folder** appear only for the folders you opened, not for their subfolders.
- **File menu:** right-click a Markdown file to add it to or remove it from Favorites, **Rename...** it on disk (its tab follows the new name), **Reveal in Finder** to show it in a Finder window, or **Delete...** it from your disk (its tab closes). Files in the **Files** section also have **Remove** (see [Opening Files](#opening-files)).

Folders that the sidebar skips, such as `node_modules`, are listed in [Settings > General > Ignored Folders](settings.md#general).

## Favorites

Starring a file as a favorite keeps it one click away:

- **To add a favorite,** right-click a file in the sidebar or a tab and choose **Add to Favorites**, or press `Cmd + D` for the file you're viewing. The **File** menu shows **Add to Favorites** or **Remove from Favorites**, depending on the file.
- **To remove a favorite,** right-click it and choose **Remove from Favorites**, or press `Cmd + D` again.
- **To see your favorites,** click the star icon in the activity bar. Favorites appear only in this panel. A favorite stays in the list even when its folder isn't open in the sidebar.

## Following Links

- **Web and email links** (starting with `http://`, `https://` or `mailto:`) open in your default browser or mail app.
- **Links to other Markdown files** (for example `[Guide](./guide.md)`) open that file in Markraw.

Which images a document can show is covered in [Rendering > Images](rendering.md#images).
