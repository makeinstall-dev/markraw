# Search

Markraw has four search fields: one finds a file by name, one finds text in the file you're viewing, one finds text in every file, and one filters the sidebar.

| Shortcut | Field | What it searches |
|---|---|---|
| `Cmd + P` | [Go to File](#command-palette) | The names of the files in your open folders |
| `Cmd + F` | [Search in file](#searching-within-a-file) | The text of the file you're viewing |
| `Cmd + Shift + F` | [Search in all files](#searching-across-files) | The text of every file in your open folders |
| `Cmd + Option + F` | [Filter files](workspace.md#sidebar-features) | The names of the files in the sidebar |

Every search ignores upper and lower case and accents: searching for `volatil` finds `volátil`, and the other way around.

## Command Palette

Press `Cmd + P` (or choose **Edit > Go to File...**) to open a search box over the window and jump to any file in your open folders:

- Type part of a file's name. You can type several words; a file matches when it contains all of them.
- Press the **Up** and **Down** arrow keys to move through the results.
- Press **Return** to open the selected file.
- Press **Escape** to close the box.

## Searching Within a File

The **Search in file** field is on the right side of the toolbar. Press `Cmd + F` (or choose **Edit > Find in File...**) to move the cursor there (the field's placeholder text shows the shortcut), then type what you're looking for:

- Every match is highlighted in yellow.
- The current match is highlighted in orange, and the document scrolls to it.
- A counter such as `2 / 5` shows which match is current and how many there are.
- Press **Return** for the next match and **Shift + Return** for the previous one, or click the up and down arrows in the field.
- To clear the search and its highlights, click the X in the field or press **Escape**.

Search in file works in all three views. In **Edit** and **Split** it highlights the Markdown text in the editor; in **Preview**, and in the preview half of **Split**, it highlights the formatted document. In the preview it finds words inside math formulas once and doesn't search the text inside diagrams (see [Rendering](rendering.md#diagrams-and-math)).

## Searching Across Files

Click the magnifying glass in the activity bar, or press `Cmd + Shift + F` (or choose **Edit > Find in All Files...**), to search the text of every Markdown file in your open folders and in the **Files** section of the sidebar (files you opened on their own):

- Results appear as you type.
- They're grouped by file, and each matching line is shown with its line number and the match highlighted.
- Click a result to open that file.
