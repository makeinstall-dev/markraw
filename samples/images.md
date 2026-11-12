# Images

## Markdown syntax

An image is a link with an exclamation mark in front. The text in brackets is the alt text, shown if the image can't load and read by screen readers:

![A landscape with mountains and a sun](assets/landscape.png)

An optional title, in quotes, appears when you hover over the image:

![A landscape with mountains and a sun](assets/landscape.png "Hover to see this title")

## Formats

| Format | Example |
|---|---|
| SVG (vector, stays sharp at any size) | ![SVG landscape](assets/landscape.svg) |
| PNG (raster, lossless) | ![PNG landscape](assets/landscape.png) |
| JPG (raster, smaller files) | ![JPG landscape](assets/photos/landscape.jpg) |

GIF and WebP work as well.

## Size and alignment

Markdown can't set an image's size, but HTML can. This is how most README files show logos and screenshots:

<img src="assets/landscape.svg" alt="Landscape at 240 pixels wide" width="240">

Centered, with a caption:

<p align="center">
  <img src="assets/landscape.svg" alt="Centered landscape" width="320">
  <br>
  <em>A centered image with a caption.</em>
</p>

Several small images side by side:

<p>
  <img src="assets/landscape.png" alt="Landscape 1" width="150">
  <img src="assets/landscape.png" alt="Landscape 2" width="150">
  <img src="assets/landscape.png" alt="Landscape 3" width="150">
</p>

Large images shrink to fit the window. **Settings → Content → Image max width** sets how wide they can get, as a percentage of the text column.

## Images as links

Wrap an image in a link to make it clickable. This one opens the [tables sample](tables.md):

[![Landscape that links to the tables sample](assets/landscape.svg)](tables.md)

## Paths

Image paths are relative to the Markdown file, just like on GitHub:

- **Same folder's `assets` subfolder:** `assets/landscape.png`
- **Deeper subfolder:** `assets/photos/landscape.jpg`
- **Parent folder:** `../Markraw/Assets.xcassets/AppIcon.appiconset/icon_256.png`, shown below

<img src="../Markraw/Assets.xcassets/AppIcon.appiconset/icon_256.png" alt="Markraw's app icon, loaded from the parent folder" width="128">

> [!NOTE]
> Markraw only loads images from inside the folder you opened. If you opened the whole repository, the icon above loads. If you opened only the `samples` folder, it's outside that folder, so it's blocked and only its alt text shows. This keeps a document from reading files you didn't open.

## A missing image

When an image can't be found, its alt text is shown instead:

![This image doesn't exist](assets/missing.png)

## Exporting

**File → Export as HTML…** embeds every local image into the exported file, so it opens anywhere without the `assets` folder. PDF export includes them too.
