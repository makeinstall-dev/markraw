# QuickLook preview (Finder)

QuickLook is the preview Finder shows when you select a file and press Space. Once you've opened Markraw at least once, pressing Space on a Markdown file in Finder shows it formatted, without opening Markraw. Diagrams, math, alerts and front matter are shown there too (see [Rendering](rendering.md)).

The preview never goes online, on purpose. Images from the web aren't loaded and show a placeholder instead. Pressing Space on a file you downloaded never sends anything over the network: a web image in a document could otherwise tell whoever put it there your IP address and that you looked at the file (a "tracking pixel"). Images on your Mac and images stored inside the document show normally. To see images from the web, open the file in Markraw.

The preview uses light or dark colors to match your Mac's appearance setting.

If pressing Space shows the Markdown text unformatted, see [QuickLook preview doesn't work](troubleshooting.md#quicklook-preview-doesnt-work).
