# Troubleshooting

This page lists problems you might run into with Markraw and how to fix each one. Some fixes use Terminal (in **Applications > Utilities**): type or paste the command shown and press Return.

## macOS blocks the app

Markraw from the website or from Homebrew is signed by its developer and checked by Apple. The first time you open it, macOS asks whether you want to open an app downloaded from the internet: click **Open**, and that's all.

If macOS says instead that *"Apple could not verify 'Markraw' is free of malware…"* (older versions of macOS say it's from an *"unidentified developer"*), you have Markraw 1.13.0 or earlier, or a copy you built yourself. Those aren't signed, and Gatekeeper, the part of macOS that checks apps downloaded from the internet, blocks them. The simplest fix is to [install the latest version](installation.md). To open the copy you have, use either fix below; you only need to do it once. It only happens to a copy you downloaded with a web browser or copied from another Mac.

### Option A: System Settings

1. In the warning, click **Done**.
2. Open **System Settings > Privacy & Security** and scroll down to **Security**.
3. Next to the message that Markraw was blocked, click **Open Anyway**, then enter your password or use Touch ID.
4. Open Markraw again and confirm.

### Option B: Terminal

This command removes the mark macOS puts on downloaded files, so Gatekeeper stops blocking Markraw. Then open the app as usual.
```bash
xattr -dr com.apple.quarantine "/Applications/Markraw.app"
```
If Markraw isn't in Applications, change the path, for example to `~/Downloads/Markraw.app`.

> On older versions of macOS you could right-click the app and choose **Open**. macOS 15 (Sequoia) removed that option, so use Option A or B.

## App is damaged

If macOS says *"Markraw.app is damaged and can't be opened"*:

- **Markraw 1.14.0 or later:** the download didn't finish properly. Move the app to the Trash and [download it again](installation.md).
- **Markraw 1.13.0 or earlier, or a copy you built yourself:** macOS has put the downloaded app in quarantine. This command clears the quarantine mark and other download marks from the app. Then open it as usual.

```bash
xattr -cr "/Applications/Markraw.app"
```

## QuickLook preview doesn't work

Images from the web never appear in QuickLook previews. That's intended, and [QuickLook preview](quicklook.md) explains why.

Markraw's QuickLook preview is set up the first time you open the app. If pressing Space on a Markdown file in Finder shows plain text instead of the formatted document, macOS is using its own text preview because Markraw isn't the app that opens Markdown files yet. To fix it, make Markraw that app:

1. Make sure you've opened Markraw at least once.
2. In Finder, right-click any `.md` file and choose **Open With > Other…** (or **Markraw**, if it's listed). Select **Markraw**, check **Always Open With**, and confirm. QuickLook then uses Markraw's preview for Markdown files.
3. Restart QuickLook with this command:
   ```bash
   qlmanage -r
   ```
4. If it still doesn't work, log out of your Mac and log back in.

To try the preview without Finder, this command opens a QuickLook preview of the file you name:
```bash
qlmanage -p /path/to/file.md
```

## A PDF breaks a page in the wrong place

Markraw keeps a code block, a table row, an image or a diagram on one page when it fits, and keeps a heading with what follows it. To move a page break, add a line that starts a new page where you want one. [Starting a new page](export.md#starting-a-new-page) has the line to paste.

## Dark themes are missing from Export as PDF

PDF export offers light themes only, because a dark theme would leave the page margins white. For a dark copy of a document, use **File > Export as HTML...**, which follows the **Export Theme** setting.

## App icon shows as generic

macOS keeps a copy of app icons and can keep showing an old or blank one. If Markraw shows a plain icon instead of its `.MD` icon, these commands delete macOS's saved icons and restart the Dock (`sudo` asks for your password):

```bash
sudo rm -rf /Library/Caches/com.apple.iconservices.store
sudo find /private/var/folders -name "com.apple.iconservices" -exec rm -rf {} +
killall Dock
```

Then open Markraw again.

## Folders or files not showing up

If some Markdown files are missing from the sidebar after you open a folder:

- Open **Settings** (`Cmd + ,`), click **General**, and look at **Ignored Folders**. Files inside folders with those names are skipped.
- Markraw lists only files ending in `.md`, `.markdown`, `.mdown` or `.mkd`. To list every file, turn on [Show all files](workspace.md#sidebar-features).
- Markraw needs permission to read the folder, and macOS may block access to some protected locations.

## markraw command shows "app not found"

The `markraw` command opens Markraw by its name. If it says the app wasn't found, macOS doesn't know about Markraw yet, because it hasn't been opened.

Open Markraw once (double-click it, or find it with Spotlight), then run the `markraw` command again.

## markraw command shows LSCopyApplicationURLsForBundleIdentifier error

If you see `LSCopyApplicationURLsForBundleIdentifier() failed`, you have an old version of the `markraw` command.

Open **Settings** (`Cmd + ,`), click **General**, and in the **Command Line Tool** section click **Uninstall** and then **Install `markraw` Command**.

## Settings don't update after CLI install/uninstall

The **Command Line Tool** section of Settings updates as soon as you install or uninstall the `markraw` command. In older versions of Markraw it didn't; if yours doesn't, close Settings and open it again.

## Search shortcuts not working

The search shortcuts (`Cmd + F` for Search in file, `Cmd + Shift + F` for Search in all files and `Cmd + Option + F` for Filter files) only work when a Markraw window is in front.

Click the Markraw window, then try the shortcut again.
