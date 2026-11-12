# Export

Export the current file from the **File** menu:

- **Export as PDF...** (`Cmd + Option + P`) — renders a clean, paginated PDF, independent of scroll position and in-file search highlights
- **Export as HTML...** — writes a self-contained HTML file with local images embedded as data URIs, so it opens correctly anywhere and prints well from a browser. If the document has diagrams or math, the Mermaid/KaTeX code (and KaTeX's fonts) is embedded too, which adds roughly 3 MB for diagrams and 0.6 MB for math.

Both use the **Export Theme** setting ([Settings > Appearance](settings.md#appearance)), which either follows your active Markdown theme or pins a specific one.
