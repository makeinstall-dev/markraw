# Plan: publishing the website at markraw.makeinstall.dev

Publish the website (`website/`, [0014](../decisions/0014-the-website-is-built-from-the-repo-s-docs-with-hugo.md)) on GitHub Pages at `https://markraw.makeinstall.dev`, deployed by a GitHub Actions workflow from each release tag.

**Status:** in progress. The workflow, its checks and the docs are written (see [Steps](#steps)); the workflow hasn't run on GitHub yet. The site goes live only once the repo is public ([going-public.md](going-public.md)), because GitHub Pages needs a public repo on a free plan and the site's download and source links point to the repo.

## Decided

- **Host:** GitHub Pages, deployed by GitHub Actions. The built site is never committed: the workflow builds `website/public` on GitHub's build machine, uploads it as a Pages artifact, and GitHub serves it. No `gh-pages` branch ([0019](../decisions/0019-the-website-is-hosted-on-github-pages-and-published-from-release-tags.md)).
- **Repository and domain:** the repo is `makeinstall-dev/markraw`, and the site is at `markraw.makeinstall.dev`, a subdomain of the domain the `makeinstall-dev` organization uses for all the maintainer's open source apps ([0023](../decisions/0023-the-repo-the-tap-and-the-website-live-under-the-makeinstall-dev-organization.md)). A subdomain needs one CNAME record, and verifying `makeinstall.dev` once for the organization covers it. `.dev` domains are HTTPS-only in every browser (the whole top-level domain is on the HSTS preload list, like `.app`); GitHub Pages issues the certificate.
- **Which commit is published:** a release tag, never `main` as it moves. `main` holds docs for features the latest release doesn't have yet. The workflow runs when `make release` pushes `v<version>` and builds that tag. A site-only fix between releases (a typo, the home page wording) is published by running the workflow by hand on `main`, only when `main` has no docs for unreleased features; otherwise it waits for the next release.
- **Base URL:** `https://markraw.makeinstall.dev/`, passed as `SITE_URL` to `scripts/website.sh build`.

## Waiting on the maintainer

Only the account owner can do these, in this order. Before any of them, the repo is transferred to `makeinstall-dev` ([going-public.md](going-public.md) → *Waiting on the maintainer*).

Now, with the repo still private:

- [x] **Verify `makeinstall.dev` for the organization** (2026-11-28), so no one else can point a Pages site at it or at its subdomains. Verifying a domain covers its immediate subdomains, so this one verification covers `markraw.makeinstall.dev` and every other app's subdomain. GitHub → your profile picture → **Your organizations** → `makeinstall-dev` → **Settings** → in the sidebar, under *Code, planning, and automation*, **Pages** → **Add a domain** → `makeinstall.dev` → **Add domain**. GitHub shows a TXT record named `_github-pages-challenge-makeinstall-dev.makeinstall.dev` and its value; add it in the registrar's DNS. Check it has arrived with `dig _github-pages-challenge-makeinstall-dev.makeinstall.dev +nostats +nocomments +nocmd TXT` (minutes, up to 24 hours), then back on that page click **Verify** (if you left the page: the **⋯** next to the domain → **Continue verifying** → **Verify**). This works while the repo is private and changes nothing for visitors. Keep the TXT record afterwards: removing it un-verifies the domain. Skip this step if the domain is already verified for the organization.

When the repo is public (after [going-public.md](going-public.md) → *Waiting on the maintainer* → flip the visibility):

- [x] **Turn on Pages for the repo** (2026-11-28): repo → **Settings** → **Pages** → *Build and deployment* → **Source: GitHub Actions**.
- [x] **Let release tags deploy** (2026-11-28). Turning on Pages creates the `github-pages` environment, which by default only accepts deployments from the default branch, so a tag's deploy would be refused. Repo → **Settings** → **Environments** → `github-pages` → *Deployment branches and tags* → keep `main` and **Add deployment branch or tag rule** → type **Tag**, pattern `v*`.
- [x] **Set the custom domain** (2026-11-28): repo → **Settings** → **Pages** → *Custom domain* → `markraw.makeinstall.dev` → **Save**. GitHub's docs say to set it here before adding the DNS record. No `CNAME` file in the repo: a workflow deploy ignores it.
- [x] **Add the DNS record** (2026-11-28, before the repo was public; the organization's verification covered it) in the registrar's DNS. If the DNS is on Cloudflare, set it to **DNS only** (grey cloud), or GitHub can't issue the certificate.

  | Type | Name | Value |
  |---|---|---|
  | CNAME | `markraw` | `makeinstall-dev.github.io` |

  The value is the organization's `github.io` name, without the repo name and not the `*.pages.github.io` name the Pages settings may show. Remove any other record for `markraw` (another CNAME, an A or AAAA record). Check it with `dig markraw.makeinstall.dev +nostats +nocomments +nocmd`: the answer starts with `markraw.makeinstall.dev. … IN CNAME makeinstall-dev.github.io.`. Back on the repo's Pages settings, wait until the DNS check succeeds. If it hasn't several minutes after the record resolves, **Remove** the custom domain, type it again and **Save**.
- [ ] **Turn on Enforce HTTPS** on the same page, once GitHub has issued the certificate (the checkbox is greyed out until then; GitHub says it can take up to 24 hours).
- [ ] **First deploy:** the first release made after this workflow was merged deploys the site by itself when `make release` pushes its tag. To go live sooner: repo → **Actions** → **Website** → **Run workflow** on `main`, only if `main` documents nothing unreleased. Older tags (v1.13.0 and before) can't be chosen: they don't contain the workflow file, and a manual run uses the workflow from the ref it runs on. Then open `https://markraw.makeinstall.dev`.
- [x] **Repo website field** (2026-11-28): repo → ⚙️ next to *About* → *Website* → `https://markraw.makeinstall.dev` (also in [going-public.md](going-public.md) → *Steps*).

## Steps

- [x] **Workflow** (8138f26) `.github/workflows/website.yml`: on a pushed `v*` tag and on `workflow_dispatch`; installs Hugo (extended) and Tailwind's standalone CLI at pinned versions matching what `make website` is used with locally (`website/README.md`); runs `SITE_URL=https://markraw.makeinstall.dev/ scripts/website.sh build`; uploads `website/public` with `actions/upload-pages-artifact` and deploys with `actions/deploy-pages`. Minimal permissions (`contents: read`, `pages: write`, `id-token: write`), one deploy at a time (`concurrency`), actions pinned to full commit SHAs. The tools are installed by `scripts/install-website-tools.sh` (Hugo 0.170.0, Tailwind 4.3.3, each download checked against its sha256). Checked locally with `actionlint` and `shellcheck`; it hasn't run on GitHub yet.
- [x] **The move to `makeinstall-dev` and `markraw.makeinstall.dev`:** every link to the repo, the tap and the site, the workflow's `SITE_URL`, and the docs name the new addresses; [0023](../decisions/0023-the-repo-the-tap-and-the-website-live-under-the-makeinstall-dev-organization.md) records the move. `CHANGELOG.md` keeps the old addresses (GitHub redirects them).
- [ ] **Check before going live:**
  - [x] The built site has no `localhost` URL left in it (links, `og:url`, canonical URLs, the sitemap), and no `markraw.app` or `carlosrberto/markraw` address. Checked on a local build with `SITE_URL=https://markraw.makeinstall.dev/`, and by the workflow on every run: `scripts/check-website-output.sh` (8138f26). The site also got a `404.html`, a `robots.txt` that names the sitemap and a sitemap without priorities (e2d2d23).
  - [x] The workflow's `build` job runs and passes on GitHub while the repo is private (2026-11-28: `build` passed in 9s on `main`; `deploy` failed with "Ensure GitHub Pages has been enabled", as expected): after this branch is merged and pushed, **Actions** → **Website** → **Run workflow** on `main`. The `deploy` job is expected to fail until Pages is on. This is the first time the Linux downloads and the build run on GitHub's build machine.
- [x] **Links to the site** (89376dc, then the move above)**:** the README (near the top), and anything else that names the site's address. The About window and `website/hugo.toml` don't hold a site URL (`hugo.toml`'s `baseURL` is the local server's, and a build takes the address from `SITE_URL`). The README's link leads nowhere until the site is live.
- [x] **Docs** (8138f26)**:** `website/README.md` (how it's deployed, the tag rule, running the workflow by hand), `AGENTS.md` (the website section and the release flow: `make release` now also publishes the site), and decision records for the hosting and the deploy rule ([0019](../decisions/0019-the-website-is-hosted-on-github-pages-and-published-from-release-tags.md); [0014](../decisions/0014-the-website-is-built-from-the-repo-s-docs-with-hugo.md) left hosting open) and the address ([0023](../decisions/0023-the-repo-the-tap-and-the-website-live-under-the-makeinstall-dev-organization.md)).
- [ ] **After going live:** check `https://markraw.makeinstall.dev` as a signed-out visitor in a private window: the home page, the docs, the gallery, the download button, the screenshots' light and dark switches, and the certificate (the browser only connects over HTTPS).
- [ ] Delete this plan and its row in the plans README.

## Notes

- The README links to `https://markraw.makeinstall.dev` near the top. Until the site is live that link is dead, so finish this plan's GitHub and DNS steps soon after the repo goes public.
- `make undo-release` doesn't roll the site back: deleting a tag starts no workflow. To restore the previous version, run the workflow by hand on the previous tag (only tags made after this workflow was merged have it).
- Another app of the maintainer's gets its site the same way: its own CNAME (`<app>` → `makeinstall-dev.github.io`) and its repo's custom domain; the organization's verification already covers it.
- Limits: a Pages site can be up to 1 GB and has a soft limit of about 100 GB of traffic a month. The built site is about 15 MB, most of it screenshots.
- A deploy replaces the whole site. A failed workflow leaves the previous deploy online.
- GitHub's pages these steps follow: "Verifying your custom domain for GitHub Pages", "Managing a custom domain for your GitHub Pages site" and "Securing your GitHub Pages site with HTTPS" (checked 2026-11-25).
