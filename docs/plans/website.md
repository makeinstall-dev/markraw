# Plan: website

A website for Markraw, built from the repo with Hugo, the way the tux site is (`~/projects/personal/tux/website`, its `README.md` and decision 0037 there). It covers what Markraw is, the user guide, a gallery of what it renders, the changelog and the download. This is task E of the [roadmap](roadmap-to-public-release.md).

**Status:** blocked on a hosting decision. The site is built: `make website` / `make website-serve` / `make website-check` in `website/` (see [website/README.md](../../website/README.md)); the decisions are in [0014](../decisions/0014-the-website-is-built-from-the-repo-s-docs-with-hugo.md). What's left is publishing it.

## Done

The steps this plan listed (skeleton and Makefile, docs pages from the guide, render hooks, pages, docs and record) are built and integrated. Beyond the plan, the build also fails on a `$` outside code in mounted Markdown, and alerts follow GitHub's rules (both in [0014](../decisions/0014-the-website-is-built-from-the-repo-s-docs-with-hugo.md)).

Checks run before integration:

- [x] `make website` builds 19 pages with no warnings; `make website-check` fails on a planted broken `.md` link and on a planted `$` in prose.
- [x] Every guide page, the gallery, the changelog, the download page and `/shortcuts/` load (headless Chrome, 390 and 1360 px wide, light and dark, no horizontal overflow). Looked at by eye: home, `/docs/`, `/docs/rendering/`, `/gallery/`, `/changelog/`, `/download/` (dark, desktop); home and `/docs/search/` at phone width (light); `/gallery/` at phone width (dark).
- [x] Mermaid, math and alerts render, checked with a temporary fixture on the rendering page, since no mounted page uses Mermaid or math outside code today. The gallery shows each sample's source next to its screenshot, so nothing renders there by design.
- [x] No contributor docs in `website/public/`: the only hit for `AGENTS|decision record` is a changelog bullet that mentions renaming `CLAUDE.md` to `AGENTS.md`.

Not verified: Mermaid diagrams don't follow a live appearance switch (the theme is set at page load). The screenshots are 1×, so the hero and the Open Graph image would be sharper after a `make screenshots` run on a Retina display.

## Hosting

Not decided here; it needs the maintainer's accounts. The options:

| Option | When | Needs |
|---|---|---|
| GitHub Pages | after the repo is public ([going-public.md](going-public.md)) | an Actions workflow running `make website`; free |
| Cloudflare Pages or Netlify | now, with the repo private | an account connected to the private repo; free tiers; build command `make website SITE_URL=…` with both tools installed in the build image |

A site published while the repo is private links downloads to `releases/latest`, which only signed-in collaborators can open. So publishing before going public only makes sense if downloads are hosted publicly too. The [signing plan](signing-and-updates.md#hosting) faces the same choice for the update feed; decide both together. A custom domain is another open question for the maintainer.

## Open questions

- Hosting and a custom domain (above).
- Search: tux's site has a client-side search index. Worth it for ~12 guide pages? This plan leaves it out; adding it later is self-contained.
