# Settings

Open Settings with `Cmd + ,` or **Markraw > Settings...**

Settings are organized into three tabs:

## Appearance

| Setting | Options | Description |
|---|---|---|
| **App Theme** | Auto, Light, Dark | Controls the window, sidebar, and toolbar appearance |
| **Export Theme** | Match Selected, or a fixed theme | Theme used for [PDF and HTML export](export.md) — either follow the active Markdown theme or pin a specific one |
| **Markdown Theme** | Auto + 23 themes | Controls the Markdown preview styling — GitHub (Light/Dark/Dimmed), Solarized (Light/Dark), Dracula, Nord, One Dark/Light, Monokai, Catppuccin (Latte/Frappé/Macchiato/Mocha), Tokyo Night, Rosé Pine, Gruvbox (Light/Dark), Everforest (Light/Dark), Kanagawa, Ayu (Mirage/Light) |

The **Auto** option for both the app and Markdown theme follows your macOS system appearance.

## Content

| Setting | Options | Description |
|---|---|---|
| **Editor Font Size** | Slider (9–32 pt) | Base font size for edit mode (default: 13pt) |
| **Preview Font Size** | Slider (11–32 pt) | Base font size for the rendered preview (default: 16pt) |
| **Content Width** | Slider (full width to 1400px) | Maximum width of the rendered Markdown content (default: 980px) |
| **Image Max Width** | Slider (10% to 100%) | Maximum width of images relative to the content area (default: 100%) |

Font sizes can also be changed on the fly with `Cmd + +` / `Cmd + =` (increase), `Cmd + -` (decrease), and `Cmd + 0` (reset). These adjust the **editor** in edit/split modes and the **preview** in preview mode, and are also in the **View** menu.

## General

| Setting | Options | Description |
|---|---|---|
| **Language** | System Default + 15 languages | The app interface language. Defaults to your macOS system language; pick a specific language to override it. Changing it prompts a restart to take effect. |
| **Reopen windows and documents at launch** | On / Off (default On) | Reopens the windows, folders, and tabs that were open when you quit ([details](workspace.md#reopening-windows-at-launch)). Off: every launch starts with one empty window. |
| **Ignored Folders** | Configurable list | Folder names to skip when scanning (e.g., `node_modules`, `.git`) |
| **Command Line Tool** | Install / Uninstall | Shows whether [`markraw`](command-line.md#command-line-tool-markraw) is installed and lets you install or remove it |

Markraw is available in English, Portuguese (Brazil), Portuguese (Portugal), Spanish, French, Italian, German, Swedish, Norwegian Bokmål, Polish, Russian, Ukrainian, Simplified Chinese, Traditional Chinese, and Japanese. By default it follows your macOS system language; the **Language** setting lets you choose a specific one.
