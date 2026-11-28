# Settings

To open Settings, choose **Markraw > Settings…** or press `Cmd + ,`. The settings are on three tabs: **Appearance**, **Content** and **General**.

## Appearance

| Setting | Choices | What it changes |
|---|---|---|
| **App Theme** | Auto, Light, Dark | The colors of the window, sidebar and toolbar |
| **Export Theme** | **Match selected theme**, or one of the Markdown themes | The colors used when you [export to HTML](export.md): either the Markdown theme you're using, or always the one you pick. PDF export has its own theme, which you choose [when you export](export.md#pdf-options) |
| **Markdown Theme** | Auto (match app) and 23 themes | The colors of the formatted document: GitHub (Light, Dark, Dimmed), Solarized (Light, Dark), Dracula, Nord, One Dark, One Light, Monokai, Catppuccin (Latte, Frappé, Macchiato, Mocha), Tokyo Night, Rosé Pine, Gruvbox (Light, Dark), Everforest (Light, Dark), Kanagawa, Ayu (Mirage, Light) |

For the app theme, **Auto** follows your Mac's light or dark appearance. For the Markdown theme, **Auto (match app)** follows the app theme: GitHub Light when the app is light, GitHub Dimmed when it's dark.

## Content

| Setting | Range | What it changes |
|---|---|---|
| **Font Size > Editor** | 9 to 32 points | The text size in the editor (13 points at first) |
| **Font Size > Preview** | 11 to 32 points | The text size of the formatted document (16 points at first) |
| **Content Width > Max width** | Full width up to 1400 pixels | How wide the formatted document can get (980 pixels at first) |
| **Content Width > Image max width** | 10% to 100% | How wide an image can get, as a share of the document's width (100% at first) |
| **Front Matter > Show front matter above the document** | On or off | Whether a file's front matter, the block of details at its top, appears as a table above the document in the preview and in PDF and HTML exports (on at first; see [Front matter](rendering.md#front-matter)) |

**Font Size** and **Content Width** each have a **Reset** button. In **Font Size** it puts both the editor and the preview back to their starting sizes; under **Max width** and **Image max width** it puts that slider back to 980 pixels or 100%.

You can also change the text size while you read or write: `Cmd + +` or `Cmd + =` makes it bigger, `Cmd + -` smaller, and `Cmd + 0` puts it back to the default. These change the editor in **Edit** and **Split** views and the preview in **Preview**. The same commands are in the **View** menu.

## General

| Setting | Choices | What it changes |
|---|---|---|
| **Language** | System Default, or one of 15 languages | The language of Markraw's menus and windows. **System Default** uses your Mac's language. Markraw needs to restart for a change to take effect, and offers to do it. |
| **Startup > Reopen windows and documents at launch** | On (at first) or off | When on, Markraw reopens the windows, folders and tabs you had open when you quit ([details](workspace.md#reopening-windows-at-launch)). When off, it always opens with one empty window. |
| **Updates > Automatically check for updates** | On (at first) or off | When on, Markraw checks for a new version once a day and asks before installing it ([details](installation.md#updating-markraw)). **Check Now** checks at once. This section appears only in versions of Markraw that can update themselves. |
| **Ignored Folders** | A list of folder names | Folders with these names, such as `node_modules` or `.git`, are skipped when Markraw lists the files in your folders. **Reset** puts back the list Markraw starts with. |
| **Command Line Tool** | Install or Uninstall | Shows whether the [`markraw` command](command-line.md#command-line-tool-markraw) is installed, and installs or removes it |

Markraw is available in English, Portuguese (Brazil), Portuguese (Portugal), Spanish, French, Italian, German, Swedish, Norwegian Bokmål, Polish, Russian, Ukrainian, Simplified Chinese, Traditional Chinese and Japanese. It uses your Mac's language unless you choose another one in **Language**.
