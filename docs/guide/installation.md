# Installation

Markraw runs on macOS 13.3 (Ventura) or later. To install it:

1. Download the latest `Markraw-<version>.dmg` from the [GitHub Releases page](https://github.com/makeinstall-dev/markraw/releases/latest).
2. Double-click the file to open it, then drag **Markraw** onto the **Applications** folder shown next to it.
3. Eject the Markraw disk in Finder's sidebar. If you downloaded `Markraw-<version>.zip` instead, double-click it and drag **Markraw.app** into your **Applications** folder.
4. Open Markraw. The first time, macOS says it's an app downloaded from the internet and asks whether you want to open it: click **Open**.

Markraw is signed by its developer and checked by Apple for malware, so macOS opens it without further steps. Version 1.13.0 and earlier weren't signed: macOS blocks those the first time, and [macOS blocks the app](troubleshooting.md#macos-blocks-the-app) shows how to open them anyway.

Once you've opened Markraw, you can preview Markdown files in Finder with the Space bar ([QuickLook preview](quicklook.md)) and choose Markraw in Finder's **Open With** menu. To open files from Terminal, see [Command line](command-line.md).

If you'd rather build Markraw yourself, see [Building from source](building-from-source.md).

## Updating Markraw

Markraw checks for a new version once a day while it's open. When it finds one, it shows what's new and asks whether to install it: click **Install Update**, and Markraw downloads it, replaces itself and opens again. To check now, choose **Markraw > Check for Updates…**. To stop the daily check, turn off **Automatically check for updates** in [Settings > General](settings.md#general).

If the **Markraw** menu has no **Check for Updates…** item, your version can't update itself: install the new version with the steps above, once. From then on it updates itself.
