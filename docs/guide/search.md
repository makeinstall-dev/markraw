# Search

Markraw has three search fields, each with its own shortcut:

| Shortcut | Field | Searches |
|---|---|---|
| `Cmd + P` | [Command palette](#command-palette) | File names across all open folders |
| `Cmd + F` | [Search in file](#searching-within-a-file) | The text of the active file |
| `Cmd + Shift + F` | [Search in all files](#searching-across-files) | The contents of every file in the open folders |
| `Cmd + Option + F` | [Filter files](workspace.md#sidebar-features) | File names in the sidebar |

Matching ignores case **and accents** — searching `volatil` finds `volátil` and vice versa. This applies to every search in the app: in-file, across files, the sidebar filter, and Quick Open.

## Command Palette

Press `Cmd + P` to open the command palette — a quick file search overlay that lets you jump to any file across all open folders:

- Type to filter files using fuzzy matching (split your query into words — all must match)
- Use **Up/Down arrows** to navigate the results
- Press **Enter** to open the selected file
- Press **Escape** to dismiss

## Searching Within a File

The toolbar includes a **Search in file** field on the right side (placeholder: `Search in file (⌘ F)`). Press `Cmd + F` to focus it, then type a query to highlight all matches:

- Matches are highlighted in **yellow**
- The active match is highlighted in **orange** and scrolled into view
- A `x / N` counter shows the current position and total matches
- Press **Enter** to jump to the next match, **Shift + Enter** for the previous, or use the chevron-up/down buttons
- Clear the field (click the X button) or press Escape to remove highlights

`Cmd + F` works in all view modes (preview, edit, and split). In edit and split the search highlights the raw Markdown in the editor; in preview and the preview half of split it highlights the rendered HTML.

In the preview, search finds words inside math formulas once and skips text inside diagrams (see [Rendering](rendering.md#diagrams-and-math)).

## Searching Across Files

Click the **Search** icon in the activity bar (or press `Cmd + Shift + F`, which opens the Search panel and focuses its field) to search file contents across all open folders:

- Type your query to search across all Markdown files
- Results are grouped by file, with matching lines shown as previews
- Each match shows the line number and highlights the matched text
- Click a result to open that file
- Search runs asynchronously with a 300ms debounce, so it responds as you type
