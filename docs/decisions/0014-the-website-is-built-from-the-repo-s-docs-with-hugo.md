# 0014. The website is built from the repo's docs with Hugo

- Status: accepted
- Date: 2026-11-11

## Context

Markraw needs a website before a public release: what it is, the user
guide, what it renders, the changelog and the download. The content
already exists in the repo: the guide in `docs/guide/`, a document per
kind of content in `samples/`, `CHANGELOG.md`, the screenshots that
`make screenshots` takes, the app icon. A site that keeps its own copies
drifts from them, and contributors would have to update two places. The
guide must keep reading well on GitHub and in Markraw itself, so it
can't take site-only front matter or syntax. The site has math and
diagrams to show, like the app, and Markraw already vendors KaTeX and
Mermaid ([0005](0005-mermaid-and-katex-are-vendored-and-lazy-loaded.md)).

## Decision

- **Stack:** Hugo, in `website/`, with its CSS from Tailwind's standalone
  CLI (no npm, no `package.json`). `make website` builds it,
  `make website-serve` serves it, `make website-check` fails on any
  warning. Building it is optional for contributors: `make test` and the
  pre-push hook don't.
- **Mounts, not copies:** `website/hugo.toml` mounts `docs/guide/*.md`,
  `CHANGELOG.md`, `samples/*.md`, `docs/screenshots/*.png`, the app icon
  and the vendored KaTeX CSS/fonts and Mermaid. Content adapters make a
  page per guide file listed in `data/docs.toml` (title from its
  `# heading`, description from its first paragraph), the changelog and
  the gallery. Contributor docs (`AGENTS.md`, `CONTRIBUTING.md`,
  `docs/decisions/`, `docs/plans/`) aren't mounted. The home page
  (`data/features.toml`) and the download page are the only words
  written for the site. The favicon and the Open Graph image are made from
  the icon and a screenshot at build time.
- **Links resolve as on GitHub:** a render hook turns repo-relative links
  into site URLs (guide page → `/docs/<path>/`, sample → `/gallery/#<name>`,
  changelog, screenshots) and other repo files into GitHub URLs. A link to
  a `.md` file with no page on the site, or an image that isn't on the
  site, fails the build. Headings get GitHub's anchors.
- **Math at build time:** Goldmark's passthrough extension with GitHub's
  delimiters (`$…$`, `$$…$$`) and Hugo's `transform.ToMath` (KaTeX)
  render math into HTML when the site is built; pages with math load the
  app's vendored `katex.min.css`. Hugo doesn't apply GitHub's dollar rules
  ([0007](0007-inline-math-follows-github-s-dollar-rules.md)), so a dollar
  sign in mounted prose is written `\$`, which GitHub and Markraw also show
  as `$`. The build **fails on a `$` outside code** in any mounted file it
  renders (the guide, `CHANGELOG.md`, `samples/README.md`) unless it's
  `\$`. `CHANGELOG.md` is generated from commit subjects, so no writing
  rule can cover it; the check does.
- **Mermaid in the browser**, from the app's vendored `mermaid.min.js`,
  only on pages with a diagram, with `securityLevel: 'strict'` as in the
  app.
- **GitHub alerts follow GitHub's and the app's rules:** a blockquote
  render hook gives GitHub's markup only to a known type with the marker
  alone on its line, a body, and a top-level blockquote. A custom title,
  an unknown type or a nested blockquote (Hugo takes all of these as
  alerts) is a plain blockquote with the marker kept as text.
- **Raw HTML is on** (Goldmark `unsafe = true`), on purpose: the
  `<kbd>` keys in `samples/README.md`, the gallery's intro, need it, as
  they do on GitHub and in Markraw. It's acceptable because only
  maintainer-reviewed repo content is mounted (no user input, no
  third-party content), and the site loads nothing from anyone else (no
  CDN, fonts or analytics) that injected markup could reach.
- **The gallery shows source:** each sample's Markdown, highlighted as
  text, next to Markraw's screenshot of it, not the sample rendered by
  Hugo. The point is "this Markdown, this is what Markraw shows"; Hugo's
  rendering would differ from Markraw's, and `samples/front-matter.md`'s
  YAML would otherwise be taken as page metadata.
- **No third-party requests:** system fonts, no CDN, no analytics. Light
  and dark follow the system's appearance, as the app does.

Hosting is a separate decision, not made here.

## Alternatives

- **A site with its own copy of the docs** (a marketing site in another
  framework): two places to update, and they drift.
- **npm Tailwind (or another JS build):** a `node_modules` tree and a
  lockfile in a Swift repo, for one CSS file.
- **Math rendered in the browser:** a KaTeX script on every page with
  math, for formulas that never change after the build.
- **KaTeX and Mermaid from a CDN, or a second copy:** a third-party
  request on every page, or two versions to keep in step; `make vendor`
  already pins and checks one.
- **Rendering the samples on the site:** shows Hugo's rendering instead of
  Markraw's, and differs from the app in exactly what the gallery is
  about (math rules, front matter, alerts).
- **Raw HTML off:** safer by default, but Goldmark drops the `<kbd>` keys
  in `samples/README.md`, so the gallery's intro reads differently from
  GitHub and Markraw. Rewriting that README for the site would put the
  site's needs into a file that's meant to read well everywhere.
- **Pinning the tools with `mise`:** a version manager added to the repo
  just for an optional build; `website/README.md` names the versions
  instead.

## Consequences

- A guide edit changes the site with no other step. Guide pages keep
  repo-relative links, GitHub anchors and no front matter, and a broken
  `.md` link fails `make website`.
- Writing `$` in a guide page as prose needs `\$`, and the build says so
  when it's missing. A guide page that wants real math has to change that
  check first.
- **Raw HTML in mounted docs needs review.** Hugo passes it through: a
  `<script>`, an event handler (`onclick=…`) or a `javascript:` link (the
  link hook passes destinations through `safeURL`) in a guide page, a
  sample's README or `CHANGELOG.md` (from commit subjects) would ship on
  the site and run in visitors' browsers. Treat HTML in those files like
  code in review; turning `unsafe` off again needs the `<kbd>` keys gone
  first.
- Upgrading KaTeX with `make vendor` or Hugo (whose built-in KaTeX
  renders the math) can make the HTML and the CSS disagree; check the
  math in a browser after either.
- The site depends on `hugo` and `tailwindcss` being installed where it's
  built (locally, or in a hosting service's build image).
- The screenshots are 1× today; a Retina run of `make screenshots`
  sharpens the site with no site change.
