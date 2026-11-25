# 0019. The website is hosted on GitHub Pages and published from release tags

- Status: superseded by [0023](0023-the-repo-the-tap-and-the-website-live-under-the-makeinstall-dev-organization.md)
- Date: 2026-11-22

## Context

[0014](0014-the-website-is-built-from-the-repo-s-docs-with-hugo.md)
builds the website from the repo's files and left hosting open. The site
is static (about 15 MB, most of it screenshots), the repo is on GitHub,
and its download and source links point there.

The site's pages are the repo's guide, samples and changelog as they are
in the commit that's built. `main` gets a feature's docs with the
feature, before the release that ships it, so a site built from `main`
would describe things the download doesn't do yet.

## Decision

- **Host:** GitHub Pages, at `https://markraw.app` (the apex domain;
  `www.markraw.app` redirects to it). The domain is set in the repo's
  Pages settings, not in a `CNAME` file: Pages ignores that file when a
  workflow deploys.
- **Deployed by a workflow, never committed:**
  `.github/workflows/website.yml` builds `website/public` on GitHub's
  build machine with `SITE_URL=https://markraw.app/ scripts/website.sh
  build`, uploads it as a Pages artifact (`actions/upload-pages-artifact`)
  and deploys it (`actions/deploy-pages`). There's no `gh-pages` branch
  and no built file in the repo.
- **A release tag is what's published.** The workflow runs on a pushed
  `v*` tag, which `make release` pushes, and builds that tag. It doesn't
  run on a push to `main`. `workflow_dispatch` runs it by hand, on a tag
  or on `main`, for a fix to the site between releases; that's the
  maintainer's call, made only when `main` has no docs for unreleased
  features. The `github-pages` environment accepts deployments from
  `main` and from `v*` tags only.
- **Pinned tools, checked downloads:** the workflow sets Hugo's and
  Tailwind's versions, the ones `make website` is used with locally
  (`website/README.md`), with the sha256 each project publishes for its
  Linux x86-64 file. `scripts/install-website-tools.sh` downloads both
  from their GitHub releases and stops on a hash mismatch. Each action is
  pinned to a full commit SHA, with its version in a comment.
- **Permissions:** the workflow's default is none. The build job gets
  `contents: read`; the deploy job gets `pages: write` and
  `id-token: write` and checks out nothing. `concurrency` keeps one
  deploy at a time and never cancels one that's running.
- **The output is checked before it's uploaded:**
  `scripts/check-website-output.sh` fails the build when a page is
  missing, when a canonical link, `og:url`, `og:image`, sitemap entry or
  the sitemap named in `robots.txt` doesn't start with the base URL, or
  when a `localhost` address is left in a page.

## Alternatives

- **Deploy on every push to `main`.** The usual Pages setup, and a typo
  fix would be live in a minute. Rejected because the docs come from the
  same commit as the code: the site would document unreleased features.
  Keeping the site's content on a separate release branch would fix that
  and add a branch to keep in step with `main` by hand.
- **Build locally in `make release` and push to a `gh-pages` branch.**
  No workflow to maintain. Rejected: built files and 15 MB of screenshot
  copies would go into git history at each release, and the result would
  depend on the tools installed on the maintainer's Mac.
- **Netlify, Cloudflare Pages or Vercel.** Each gives preview builds and
  redirects that Pages doesn't. Rejected for now: a second account and
  its access to the repo, for a site that needs neither feature. Nothing
  in the site depends on Pages, so moving later means a new workflow and
  new DNS records.
- **`actions/configure-pages`, or an action that installs Hugo.** The
  first reads the base URL from the Pages settings, and fails when Pages
  is off; the base URL is fixed here, so the build job runs without it
  (and before Pages is turned on). The second would be one more
  third-party action to pin and trust for what a checked download does.
- **The site at `carlosrberto.github.io/markraw`.** No domain to buy.
  Rejected: every URL would change if the repo is renamed or moved, and
  the site would need a base path.

## Consequences

- `make release` publishes the site as well as the app: the tag it
  pushes starts the workflow. A release whose website build fails is
  still released; the previous site stays online until the workflow is
  run again.
- `make undo-release` deletes the tag and the release, not the deployed
  site. To put the previous release's site back, run the workflow by hand
  on that release's tag.
- A tag made before the workflow existed (up to `v1.13.0`) has no
  workflow file, so the workflow can't be run on it. The first deploy is
  from `main` or from the next release.
- A tools upgrade is two edits: the versions and hashes in the workflow,
  and the table in `website/README.md`. The build runs on Linux with the
  same versions as on the maintainer's Mac, not the same binaries.
- A deploy replaces the whole site. Pages has no server-side redirects
  (a moved page needs an `aliases` entry in `data/docs.toml`) and serves
  `404.html` for an unknown address.
- Until the repo is public, Pages isn't available on the free plan: the
  build job can run, the deploy job fails.
