# QuickLook preview (Finder)

After launching Markraw at least once, you can preview Markdown files in Finder by selecting a `.md` file and pressing **Space**. The rendered Markdown appears in the QuickLook popup — no need to open the full app. Diagrams, math, alerts and front matter render there too (see [Rendering](rendering.md)).

QuickLook previews render **fully offline by design**: remote images are intentionally not loaded (they show a placeholder). Pressing Space on a file you downloaded should never make network requests on your behalf — a document embedding a remote image would otherwise report your IP and the fact that you previewed it (a "tracking pixel"). Local and embedded (`data:`) images render normally; open the file in Markraw itself to see `https://` images.

QuickLook follows the macOS light/dark appearance.

If pressing Space shows raw text instead of a rendered preview, see [QuickLook preview doesn't work](troubleshooting.md#quicklook-preview-doesnt-work).
