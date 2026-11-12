# Plan: website

A website for Markraw, built from the repo with Hugo, the way the tux site is (`~/projects/personal/tux/website`, its `README.md` and decision 0037 there). It covers what Markraw is, the user guide, a gallery of what it renders, the changelog and the download. This is task E of the [roadmap](roadmap-to-public-release.md).

**Status:** proposed. It waits for the user-guide split (done) and the screenshots (done: `make screenshots`, [docs/screenshots.md](../screenshots.md)). Building and reviewing it locally needs nothing else; **publishing it is blocked** on a hosting decision and on downloads anyone can reach (see [Hosting](#hosting)).

## What's already decided

From the roadmap, not to be reopened:

- **Stack:** Hugo, CSS from **Tailwind's standalone CLI** (not npm), in `website/`, built by `make website`, served by `make website-serve`.
- **Built from the repo, nothing copied:** Hugo module mounts for `docs/guide/`, `CHANGELOG.md`, `samples/` and `docs/screenshots/`; a `data/docs.toml` that maps files to pages. Contributor docs (`AGENTS.md`, `CONTRIBUTING.md`, `docs/decisions/`, `docs/plans/`) stay out.
- **Render hooks:** links (repo-relative `.md` → site URLs), headings (GitHub-style anchors), Mermaid code blocks, math (Hugo's passthrough extension plus KaTeX), GitHub alerts (blockquote hook).
- **Pages:** home, docs, a rendering gallery (each sample next to a screenshot of Markraw rendering it), keyboard shortcuts, changelog, download.
- **Positioning:** "a native Markdown workspace for your repos and docs folders". The home sections: several folders per window and session restore; finding anything (⌘P, search inside every file, accent-insensitive); renders like GitHub (Mermaid, math, alerts, front matter, offline); read, edit or split, with live reload; private by design (no telemetry, offline QuickLook, nothing written into your folders); runs on macOS 13.3+; self-contained HTML and PDF export; the `markraw` command; 15 languages. **Don't name or copy competitors.**
- **Hosting options:** Cloudflare Pages or Netlify while the repo is private (GitHub Pages from a private repo needs a paid plan), or GitHub Pages once it's public.

Choices this plan makes that the roadmap left open are marked **Decision for the worker**.

## Tools

On the maintainer's Mac: `hugo v0.169.0+extended` (Homebrew) and `tailwindcss v4.3.3` (standalone), the same versions as tux pins. **Decision for the worker:** don't add `mise` to Markraw just for this. `website/README.md` names the versions and how to install them (`brew install hugo`; Tailwind's single binary from its GitHub releases). `make website` stops with that message when either is missing. The website is optional for contributors: `make test` and the pre-push hook don't build it.

## Layout

```
website/
├── README.md                 # how to run it, what's where, how to change it (like tux's)
├── hugo.toml                 # settings + mounts
├── data/
│   ├── docs.toml             # which guide pages, at what path, in what order
│   ├── features.toml         # the home page sections (the positioning above)
│   └── gallery.toml          # which samples, in what order, which screenshot
├── content/
│   ├── _index.md             # home: title and description only
│   ├── docs/_content.gotmpl  # content adapter: a page per docs.toml entry
│   ├── gallery/_content.gotmpl
│   ├── changelog/_content.gotmpl
│   └── download.md
├── layouts/
│   ├── baseof.html, home.html, docs/, gallery/, …
│   └── _markup/              # render-link, render-heading, render-image,
│                             # render-codeblock-mermaid, render-passthrough,
│                             # render-blockquote (alerts)
├── assets/css/main.css       # Tailwind input; tailwind.css is generated (gitignored)
└── static/                   # favicon, og image
```

`.gitignore`: `website/public/`, `website/resources/`, `website/.hugo_build.lock`, `website/assets/css/tailwind.css`.

## Steps

### 1. Skeleton and Makefile

- [ ] `website/hugo.toml` modeled on tux's: `autoHeadingIDType = "github"`, Goldmark's `unsafe` left **off** (the guide and the samples have no raw HTML today; turn it on only if a page needs it, and say which), `[markup.highlight] noClasses = false`, `disableKinds = ["taxonomy", "term", "rss"]`, `params.repo = "https://github.com/carlosrberto/markraw-app"`, `params.branch = "main"`.
- [ ] Mounts (paths relative to `website/`):

  | Source | Target | Files |
  |---|---|---|
  | `../docs/guide` | `assets/repo/docs/guide` | `*.md` |
  | `../CHANGELOG.md` | `assets/repo/CHANGELOG.md` | |
  | `../samples` | `assets/repo/samples` | `*.md`, `assets/**` |
  | `../docs/screenshots` | `static/screenshots` and `assets/screenshots` | `*.png` |
  | `../Markraw/Resources/vendor/katex` | `static/vendor/katex` | `katex.min.css`, `fonts/*.woff2` |
  | `../Markraw/Resources/vendor/mermaid.min.js` | `static/vendor/mermaid.min.js` | |
  | `../Markraw/Assets.xcassets/AppIcon.appiconset` | `assets/icon` | `icon_512.png` (favicon, header logo) |
  | `assets`, `content`, `layouts`, `static`, `data` | themselves | |

  **Decision for the worker:** reuse the app's vendored KaTeX and Mermaid (`make vendor` keeps them pinned and checked) rather than a CDN or a second copy. Check that Hugo's built-in KaTeX (used by `transform.ToMath`, step 3) produces markup the vendored 0.16 CSS styles correctly. If the versions disagree visibly, note it in `website/README.md` and use the CSS that matches Hugo's output.
- [ ] Makefile, after tux's: `SITE_URL ?= http://localhost:1313/`, `SITE_PORT ?= 1313`, `TAILWIND = cd website && tailwindcss -i assets/css/main.css -o assets/css/tailwind.css`.
  - `website` (`$(TAILWIND) --minify`, then `hugo --gc --minify --baseURL $(SITE_URL)`, output in `website/public/`);
  - `website-serve` (Tailwind `--watch` in the background plus `hugo server`);
  - `website-check` (build with `--panicOnWarning`; skip with a message when the tools are missing).
  Add them to `.PHONY`, `make help` and the header comment.

### 2. Docs pages from the guide

- [ ] `data/docs.toml`, groups and order (**Decision for the worker**; titles come from each page's `# heading`):
  - **Start:** `installation`, `workspace` (Workspace and windows)
  - **Use:** `editing`, `search`, `rendering`, `export`, `quicklook`, `command-line`, `settings`, `keyboard-shortcuts`
  - **Help:** `troubleshooting`, `building-from-source`
- [ ] `content/docs/_content.gotmpl`: a page per entry at `/docs/<path>/`, from the mounted file, as tux's adapter does. The first paragraph becomes the description. No front matter is added to the guide; it must keep reading well on GitHub.
- [ ] `/shortcuts/` is the keyboard-shortcuts guide page under a second URL in the top nav (an alias to `/docs/keyboard-shortcuts/`, not a copy).

### 3. Render hooks

- [ ] **Links** (`render-link.html`): resolve repo-relative links the way GitHub would, from the linking file's folder:
  - `docs/guide/x.md#a` → `/docs/x/#a`
  - `samples/x.md` → `/gallery/#x`
  - `CHANGELOG.md` → `/changelog/`
  - any other repo file → `{{repo}}/blob/main/<path>`
  - external links unchanged, with `rel="noopener"`
  
  **An unknown `.md` target fails the build** (`errorf`), so a broken link can't ship.
- [ ] **Headings** (`render-heading.html`): GitHub-style ids (already via `autoHeadingIDType`) plus a hover anchor link.
- [ ] **Images** (`render-image.html`): `screenshots/…` and `../screenshots/…` → `/screenshots/…`; anything else relative → the raw GitHub URL or fail. Your call, but don't ship broken images.
- [ ] **Mermaid** (`render-codeblock-mermaid.html`): output `<pre class="mermaid">` with the escaped source and mark the page (`.Page.Store.Set "hasMermaid" true`). `baseof.html` loads `/vendor/mermaid.min.js` only on marked pages and runs it with `securityLevel: 'strict'`, theme following `prefers-color-scheme`.
- [ ] **Math:** enable Goldmark's passthrough extension with `$$…$$` (block) and `$…$` (inline) delimiters. `render-passthrough.html` renders with `transform.ToMath` (KaTeX at build time, no math JS in the browser); pages with math load `/vendor/katex/katex.min.css`. Hugo's `$…$` doesn't follow GitHub's rules ([0007](../decisions/0007-inline-math-follows-github-s-dollar-rules.md)): "costs $5 and $10" would become math. **Decision for the worker:** grep the mounted Markdown for `$` outside code. Where prose uses a dollar sign, escape it as `\$` in the source, which GitHub also treats as a literal. Don't change the delimiters away from GitHub's syntax.
- [ ] **Alerts** (`render-blockquote.html`, `.Type == "alert"`): GitHub's markup, `div.markdown-alert.markdown-alert-<type>` with the Octicon and title, styled to match. Plain blockquotes otherwise.

### 4. Pages

- [ ] **Home** (`layouts/home.html` + `data/features.toml`): the positioning line as the headline, `preview-basics-light`/`-dark` (`<picture>` with `prefers-color-scheme`) as the hero, then the sections listed above, each with a short paragraph and a screenshot where one exists. These are the only words written for the site; everything else comes from the repo.
- [ ] **Docs:** a sidebar nav from `docs.toml`, an on-page TOC for h2/h3, previous/next links.
- [ ] **Gallery** (`data/gallery.toml` + adapter): for each sample (`basics`, `code`, `tables`, `images`, `diagrams`, `math`, `alerts`, `front-matter`, `long-document`), the file's **source** (highlighted, `transform.Highlight`) next to `sample-<name>-light.png` (for basics, `preview-basics-light.png`; for `long-document`, `toc-light.png`), with an anchor `#<name>`. The intro comes from `samples/README.md`. **Decision for the worker:** show the source as text, not rendered by Hugo. The point is "this Markdown → this is what Markraw shows", and `front-matter.md` starts with YAML that Hugo would otherwise eat as page metadata.
- [ ] **Changelog:** `CHANGELOG.md` rendered as one page, the `## [x.y.z] - date` headings as anchors.
- [ ] **Download:** requirements (macOS 13.3+, Apple Silicon or Intel), the latest-release link (`{{repo}}/releases/latest`), the first-launch Gatekeeper steps until signed builds exist (link the installation guide; don't repeat it), and the Homebrew line once [going-public.md](going-public.md) adds the cask.
- [ ] **Look:** light and dark (`prefers-color-scheme`), readable at phone width with no horizontal scroll. Favicon and header logo from the app icon. An Open Graph image (`og.png`, 1200×630) cut from `preview-basics-light`.

### 5. Docs and record

- [ ] `website/README.md` (run it, what's where, how to change it), after tux's.
- [ ] `AGENTS.md`: the `website/` folder in the directory map, the `make website*` targets, and the rule that guide pages are the site's source (repo-relative links, GitHub anchors, no front matter).
- [ ] **Decision record** in the same commit: "The website is built from the repo's docs with Hugo". Cover the stack, mounts not copies, build-time math, Mermaid and KaTeX from the app's vendor folder, and the gallery showing source. The hosting choice gets its own record when it's made.
- [ ] Delete this plan and its README row when the site is published, or when the maintainer decides the unpublished site is done; say which in the commit.

## Hosting

Not decided here; it needs the maintainer's accounts. The options:

| Option | When | Needs |
|---|---|---|
| GitHub Pages | after the repo is public ([going-public.md](going-public.md)) | an Actions workflow running `make website`; free |
| Cloudflare Pages or Netlify | now, with the repo private | an account connected to the private repo; free tiers; build command `make website SITE_URL=…` with both tools installed in the build image |

A site published while the repo is private links downloads to `releases/latest`, which only signed-in collaborators can open. So publishing before going public only makes sense if downloads are hosted publicly too. The [signing plan](signing-and-updates.md#hosting) faces the same choice for the update feed; decide both together. A custom domain is another open question for the maintainer.

## Checks before it's integrated

- [ ] `make website` builds with no warnings; `make website-check` fails on a planted broken `.md` link.
- [ ] Every guide page, the gallery, the changelog and the download page render; Mermaid and math render on the rendering page and in the gallery; alerts look like GitHub's.
- [ ] Both themes and phone width checked in a browser (`make website-serve`). Say which pages you actually looked at.
- [ ] No contributor docs in `website/public/` (`rg -l 'AGENTS|decision record' website/public` finds nothing unexpected).

## Open questions

- Hosting and a custom domain (above).
- Search: tux's site has a client-side search index. Worth it for ~12 guide pages? This plan leaves it out; adding it later is self-contained.
