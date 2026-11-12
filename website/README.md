# The website

Markraw's website is built with [Hugo](https://gohugo.io), and its CSS
with [Tailwind](https://tailwindcss.com). It's built from what the repo
already has: the user guide in `docs/guide/`, the documents in
`samples/`, `CHANGELOG.md`, the screenshots in `docs/screenshots/`, the
app icon and the app's vendored KaTeX and Mermaid. A change to a guide
page changes the site; nothing is copied here. Why it's built this way:
[decision 0014](../docs/decisions/0014-the-website-is-built-from-the-repo-s-docs-with-hugo.md).

## Run it

You need `hugo` (`brew install hugo`; built with v0.169, extended) and
Tailwind's standalone CLI as `tailwindcss` on your `PATH` (built with
v4.3): the single binary from [its
releases](https://github.com/tailwindlabs/tailwindcss/releases), not
npm's. `make website` stops and says so when either is missing.

```sh
make website-serve                  # http://localhost:1414, rebuilt as you change it (SITE_PORT=...)
make website                        # website/public (SITE_URL=https://... where it's served)
make website-check                  # a build that fails on any warning; skipped without the tools
```

The website is optional for contributors: `make test` and the pre-push
hook don't build it. It isn't published anywhere yet; where it will be
hosted is an open decision.

## What's where

| Path | What |
| --- | --- |
| `hugo.toml` | the settings and the mounts: which repo files the site reads, and where |
| `data/docs.toml` | which guide pages are docs pages, at what path, in which group and order |
| `data/gallery.toml` | which samples the gallery shows, in what order, next to which screenshot |
| `data/features.toml`, `layouts/home.html` | the home page: the only words written for the site |
| `content/docs/_content.gotmpl` | makes a docs page per `data/docs.toml` entry |
| `content/_content.gotmpl` | makes `/changelog/` (`CHANGELOG.md`) and `/gallery/` (its intro is `samples/README.md`) |
| `content/download.md`, `layouts/download.html` | the download page |
| `layouts/_markup/` | render hooks: links, headings, images, Mermaid, math, GitHub alerts |
| `layouts/_partials/func/` | helpers: a repo file as a page (`doc.html`), a repo path as a site URL (`resolve.html`, `url.html`), the version (the changelog's first `## [x.y.z]`), the Open Graph image |
| `assets/css/main.css` | the Tailwind input: colors (light and dark), the Markdown styles, alerts |
| `assets/css/chroma.css` | code colors, generated (below) |

Images are made at build time: the favicon and header logo are resized
from `Markraw/Assets.xcassets/AppIcon.appiconset/icon_512.png`, and the
Open Graph image (1200×630) is cut from the top of
`docs/screenshots/preview-basics-light.png`.

## Changing it

- **Words on a docs page:** edit the guide page itself, as GitHub reads
  it. It has no front matter: its `# heading` is the page's title and its
  first paragraph is the description (`description` in `data/docs.toml`
  replaces it when the first paragraph is a list or a table).
- **A new guide page:** add it to `data/docs.toml`. **A new sample:** add
  it to `data/gallery.toml` with its screenshot.
- **Links** in the guide stay repo-relative, as GitHub resolves them. The
  site turns `docs/guide/x.md#a` into `/docs/x/#a`, `samples/x.md` into
  `/gallery/#x`, `CHANGELOG.md` into `/changelog/`, a screenshot into
  `/screenshots/…`, and any other repo file into its GitHub URL. A link to
  a `.md` file with no page on the site fails the build, so a broken link
  can't ship.
- **Images** in the guide can only be screenshots (`docs/screenshots/`)
  or remote URLs; anything else fails the build, since a raw GitHub URL
  wouldn't load while the repo is private.
- **Dollar signs:** Hugo reads `$…$` as math (`$$…$$` as display math)
  everywhere outside code. It doesn't follow GitHub's rules for prices
  ([0007](../docs/decisions/0007-inline-math-follows-github-s-dollar-rules.md)),
  so a dollar sign in prose is written `\$`, which GitHub and Markraw also
  show as a plain `$`. The build fails on a `$` outside code (fenced
  blocks and inline code are skipped) in any file it renders: the guide,
  `CHANGELOG.md` (generated from commit subjects, so a `$` in a subject
  stops the site until it's escaped there) and `samples/README.md`. The
  other samples are shown as source, so their `$` math is fine. A guide
  page that wants real math needs that check (`func/doc.html`) changed
  first.
- **Raw HTML** is on (`unsafe = true`) for the `<kbd>` keys in
  `samples/README.md`, the gallery's intro; the guide has none. Hugo
  passes HTML through as it is, so a `<script>`, an event handler or a
  `javascript:` link written as HTML in a guide page, a sample's README or
  `CHANGELOG.md` would run on the site: review HTML in those files like
  code ([0014](../docs/decisions/0014-the-website-is-built-from-the-repo-s-docs-with-hugo.md)).
  A Markdown link to a `javascript:`, `vbscript:` or `data:` URL fails the
  build (`render-link.html`).
- **Alerts** follow GitHub's and Markraw's rules (`render-blockquote.html`):
  only a top-level `> [!NOTE]`/`[!TIP]`/`[!IMPORTANT]`/`[!WARNING]`/`[!CAUTION]`
  with the marker alone on its line and a body. A custom title, an unknown
  type or a nested blockquote stays a plain blockquote, marker included.
- **The look** is in `layouts/` and `assets/css/main.css`. Check it in
  light and dark and at phone width.
- **Light and dark** follow the system's appearance unless the header's
  theme toggle fixes one
  ([0016](../docs/decisions/0016-the-website-has-a-theme-switch-over-the-system-appearance.md)).
  `head/theme.html` applies a saved choice before the stylesheet;
  `layout/theme.html` runs the toggle. Write a theme-dependent rule inside
  `main.css`'s `@variant dark { … }` (or `light`), never a bare
  `prefers-color-scheme` query, or a fixed theme won't reach it. A
  `<source>` with a dark image needs `data-dark-shot` (the screenshot
  component sets it).

### Code colors

`assets/css/chroma.css` is GitHub's light and dark Chroma styles, each
inside `main.css`'s `light` or `dark` variant (so no light color leaks into
dark, whether the theme comes from the system or the theme toggle). To
regenerate it, from `website/`:

```sh
{ echo '/* Code highlighting: Chroma'"'"'s classes (markup.highlight.noClasses = false),'
  echo '   GitHub'"'"'s light and dark styles, each scoped to its theme (main.css'"'"'s light'
  echo '   and dark variants) so no light color leaks into dark. Generated: see'
  echo '   website/README.md ("Code colors"). */'
  echo '.chroma {'
  for m in light:github dark:github-dark; do
    echo "  @variant ${m%%:*} {"
    hugo gen chromastyles --style=${m#*:} --omitClassComments | rg -v '^/\* Generated|^\s*$|\.bg \{|^\.chroma \{' | sed -e 's/^\.chroma /\& /' -e 's/^/    /'
    echo '  }'
  done
  echo '}'; } > assets/css/chroma.css
```

## Math and diagrams

- **Math** is rendered at build time by Hugo's built-in KaTeX
  (`transform.ToMath`, in `render-passthrough.html`): no math script runs
  in the browser. Pages with math load the app's vendored
  `katex.min.css` and fonts (KaTeX 0.16, from `make vendor`). Hugo's
  KaTeX output and that CSS were checked to agree in a browser (fonts
  load, layout correct); if a later Hugo or `make vendor` upgrade makes
  them disagree visibly, use the CSS that matches Hugo's output.
- **Mermaid** diagrams are drawn in the browser by the app's vendored
  `mermaid.min.js`, loaded only on pages that have one, with
  `securityLevel: 'strict'` and the page's theme
  (`head/mermaid.html` keeps each diagram's source and redraws it when
  the theme changes, one draw at a time, swapping each new drawing
  in when it's ready).
- No guide page renders a diagram or math today (the rendering page shows
  their syntax as code), and the gallery shows samples as source next to
  screenshots. The hooks are there for when a page does.

## Screenshots

The screenshots are 2× (2560×1600 pixels for a 1280×800-point window),
taken by `make screenshots` on a Retina display. The pages show them at
1280×800 (`components/shot.html` sets the `<img>` size), and the Open Graph
image is scaled from `preview-basics-light.png`, so a run at another scale
needs no change here.
