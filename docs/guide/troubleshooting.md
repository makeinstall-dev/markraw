# Troubleshooting

## macOS blocks the app

Markraw isn't signed with an Apple Developer ID or notarized, so on first launch macOS Gatekeeper blocks the downloaded copy with a message like *"Apple could not verify 'Markraw' is free of malware…"* (older macOS versions call it an *"unidentified developer"*). This is expected for an unsigned app and only affects copies downloaded through a browser (which macOS tags with a quarantine flag). Pick either fix below — you only need to do it once.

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

## App is damaged

If you see *"Markraw.app is damaged and can't be opened"*, macOS has quarantined the downloaded file.

**Fix:**
```bash
xattr -cr "/Applications/Markraw.app"
```

Then open the app normally.

## QuickLook preview doesn't work

Note: remote images never load in QuickLook previews — that's intentional (see [QuickLook preview](quicklook.md)), not a rendering failure.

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

## App icon shows as generic

macOS caches app icons aggressively. If you see a generic icon instead of the `.MD` icon:

```bash
sudo rm -rf /Library/Caches/com.apple.iconservices.store
sudo find /private/var/folders -name "com.apple.iconservices" -exec rm -rf {} +
killall Dock
```

Then relaunch the app.

## Folders or files not showing up

If some Markdown files don't appear when you open a folder:

- **Check the ignored folders list** — go to **Settings** (`Cmd + ,`) > **General** tab and check the **Ignored Folders** section. Files inside ignored folders are skipped.
- **File extensions** — only `.md`, `.markdown`, `.mdown`, and `.mkd` files are recognized (turn on [Show all files](workspace.md#sidebar-features) to list everything).
- **Permissions** — the app needs read access to the folder. If you opened a folder from a restricted location, macOS may have blocked access.

## markraw command shows "app not found"

The `markraw` CLI tool uses `open -a` to launch Markraw. If you see an "app not found" error, the app must be launched at least once so macOS registers it in its application database.

**Fix:** Open Markraw manually (double-click the `.app` or use Spotlight), then try the `markraw` command again.

## markraw command shows LSCopyApplicationURLsForBundleIdentifier error

If you see `LSCopyApplicationURLsForBundleIdentifier() failed`, you are using an older version of the CLI tool that relied on a bundle identifier to launch the app.

**Fix:** Re-install the CLI tool from **Settings** (`Cmd + ,`) > **General** tab > **Command Line Tool** > click **Uninstall**, then click **Install**. The updated tool uses `open -a` with the app name instead.

## Settings don't update after CLI install/uninstall

The Settings window now auto-updates the Command Line Tool section immediately after installing or uninstalling. If you are running an older build where the status does not refresh, close and reopen Settings to see the updated state.

## Search shortcuts not working

The search shortcuts — `Cmd + F` (Search in file), `Cmd + Shift + F` (Search in all files), and `Cmd + Option + F` (Filter files in sidebar) — require the app window to be focused.

**Fix:** Click on the Markraw window to bring it to the foreground, then try the shortcut again.
