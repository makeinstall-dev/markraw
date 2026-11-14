# Plan: going public

Make the Markraw repository public and ship the first public release: a repo that explains itself, a Homebrew cask, the website as the landing page, and upgrade notes for people coming from the private builds. It's the last step of the [roadmap](roadmap-to-public-release.md), after signing ([signing-and-updates.md](signing-and-updates.md)) and the website (built in `website/`, [0014](../decisions/0014-the-website-is-built-from-the-repo-s-docs-with-hugo.md); not published yet).

**Status:** blocked on signing and notarization ([signing-and-updates.md](signing-and-updates.md)), which is blocked on a paid Apple Developer account. Parts marked *can start now* don't depend on it.

## Why after signing

- An unsigned app needs the Gatekeeper workaround (*Open Anyway*, or `xattr -dr com.apple.quarantine`) on every download. That's acceptable for a private beta, but a poor first impression for a public one.
- **A Homebrew cask quarantines what it downloads**, unlike tux's formula, which installs a binary Homebrew doesn't quarantine. So an unsigned cask hits the same Gatekeeper wall. Homebrew has also been tightening its rules for apps that fail Gatekeeper; check its current cask documentation before relying on this.
- Sparkle's update feed is a release asset. It only becomes reachable by installed copies when the repo is public, or when the feed is hosted elsewhere ([signing-and-updates.md](signing-and-updates.md#hosting)).

## Waiting on the maintainer

Only the account owner can do these:

- [ ] **Decide the repo's public name.** It's `carlosrberto/markraw-app` today. Renaming to `markraw` before going public is the cheapest moment: GitHub redirects the old URLs, but `SPARKLE_FEED_URL`, the README's download links, `make release` and installed copies' feed URL all name it. Keep it or rename it; this plan works with either.
- [ ] **Decide what to do about commit metadata.** Every commit's author name and email become public with the history. Rewriting history isn't worth it; check that you're fine with what `git log --format='%an <%ae>' | sort -u` shows.
- [ ] **Flip the visibility:** `gh repo edit carlosrberto/markraw-app --visibility public --accept-visibility-change-consequences` (with the personal account, as `make release` uses it), once everything in [Before the switch](#before-the-switch) is checked.
- [ ] **Upload the social preview image** (Settings → General → Social preview). GitHub's UI only; `gh` can't set it. Use the website's `og.png` (1200×630).
- [ ] **Turn on private vulnerability reporting** (Settings → Code security), so `SECURITY.md` can point to it.
- [ ] **Decide hosting** for the website and, if the repo stays private longer, for downloads ([Website hosting](#website-hosting)).

## Steps

### Before the switch

- [x] **Scan the whole history for secrets** (done 2026-11-12: gitleaks over every branch's 290 commits and the untracked files found nothing, no commit ever touched a `sparkle_private_key`; semgrep's Swift, JavaScript, secrets and security-audit packs flagged only the website's templates, where the one real issue, `javascript:` Markdown links, now fails the build). Rerun before the switch if much has changed: `gitleaks git . --log-opts="--all" --redact` (`brew install gitleaks`) and `semgrep scan --metrics=off --config p/swift --config p/javascript --config p/secrets --config p/security-audit --exclude Markraw/Resources/vendor --exclude '*.min.js' --exclude website/public .`. Anything found in history gets rotated, not just deleted; `sparkle_private_key` (auto-updates branch) must never be committed.
- [x] **Read the tree as a stranger would** (done 2026-11-12): no personal paths or TODOs; the bundle ids, copyright and repo links are public by design; `make release`'s default `gh` account moved to a gitignored `Makefile.local`. Before the switch, reread this plan's tap notes, which name the maintainer's other projects. `docs/plans/` and `docs/decisions/` stay public by design.
- [ ] `README.md`: lead with the website's positioning line ("a native Markdown workspace for your repos and docs folders"), keep the screenshot and feature list, link the website. Remove the first-launch Gatekeeper note once releases are signed.
- [x] `SECURITY.md` (done 2026-11-12; its reply-time line, "within a week", is the maintainer's to confirm): how to report privately (GitHub's private vulnerability reporting) and what's in scope. The interesting surface is rendering untrusted Markdown; link [0006](../decisions/0006-csp-inline-scripts-and-the-assets-host-never-unsafe-eval.md) and [0004](../decisions/0004-the-readable-root-is-limited-to-the-folders-the-user-opened.md). Add it to `project.yml`'s `fileGroups`.
- [x] `CONTRIBUTING.md` checked against `AGENTS.md`: build steps, the file tables, `make test`, Conventional Commits and the hooks, linear history, the docs rules, and links to the decision records. `AGENTS.md` stays the reference; `CONTRIBUTING.md` points to it.
- [x] **Issue templates** (done 2026-11-14): `.github/ISSUE_TEMPLATE/` has a bug report form (Markraw and macOS versions, steps, expected, actual, optional Markdown) and a feature request form; blank issues are allowed and the chooser links to private vulnerability reporting.

### About and topics

- [x] **Description and topics** (set 2026-11-12 with `gh repo edit`):
  - **Description:** "A free, open-source Markdown viewer and editor for macOS, for your docs folders and repos: GitHub-style rendering with Mermaid diagrams, math and alerts, Finder previews, and PDF/HTML export." If the home page headline drops "repos", drop it here too.
  - **Topics:** `markdown`, `markdown-viewer`, `markdown-editor`, `markdown-preview`, `macos`, `macos-app`, `swift`, `swiftui`, `quicklook`, `quicklook-plugin`, `mermaid`, `katex`, `math`, `gfm`, `github-flavored-markdown`, `cli`, `open-source`.
- [ ] **Website:** set the repo's website field to the published site's URL.

### Homebrew cask

**Decision for the worker:** start in the existing tap, `carlosrberto/homebrew-tap` (checked out at `../homebrew-tap`, which has tux's formula), as `Casks/markraw.rb`, so `brew install --cask carlosrberto/tap/markraw` works. Submitting to Homebrew's official `homebrew/cask` comes later, if Markraw meets its notability rules. That's an open question, not a step.

- [ ] `scripts/cask.sh <tag>` prints the cask for a release, after tux's `scripts/formula.sh`. It reads the zip's sha256 from the release (or from a local `make dist`). The cask:
  - `version`, `sha256`, `url "https://github.com/carlosrberto/<repo>/releases/download/v#{version}/Markraw-#{version}.zip"`
  - `name "Markraw"`, `desc`, `homepage` (the website, or the repo until it's up)
  - `depends_on macos: ">= :ventura"`. Cask syntax names major versions only, so 13.0–13.2 can install it, though Markraw needs 13.3 ([0008](../decisions/0008-macos-13-3-is-the-minimum.md)). The cask's `caveats` say so.
  - `auto_updates true` (Sparkle updates it; [signing-and-updates.md](signing-and-updates.md) asks for this)
  - `app "Markraw.app"`
  - `zap trash:` `~/Library/Preferences/com.carlosroberto.markraw.plist`, the legacy `~/Library/Preferences/Markraw.plist` ([0009](../decisions/0009-a-bundle-identifier-and-a-preferences-migration-where-the-legacy-domain-wins.md)), `~/Library/Saved Application State/com.carlosroberto.markraw.savedState`, and Sparkle's caches under `~/Library/Caches/com.carlosroberto.markraw`. Verify each path exists on a real install before listing it.
  - The `markraw` command (`/usr/local/bin/markraw`, installed from the app's menu) isn't the cask's to remove. Say in `caveats` how to uninstall it: Settings → General → Command Line Tool → Uninstall ([command-line guide](../guide/command-line.md)).
- [ ] `make release` updates the tap the way tux's does (`TAP ?= ../homebrew-tap`): write the cask, commit `markraw <version>` in the tap, push. `make undo-release` reverts that commit. Keep `make release GH=gh` working for contributors without a tap checkout (skip the cask step with a message).
- [ ] Check it with `brew audit --cask --strict carlosrberto/tap/markraw` and a real `brew install --cask` on a Mac without Markraw. Check the app opens without a Gatekeeper prompt; that only holds once releases are notarized.
- [ ] Docs: the install page (`docs/guide/installation.md`) gets the Homebrew line first; the website's download page shows it.

### Landing page

- [ ] The website (`website/`, see [Website hosting](#website-hosting)) is published and is the repo's homepage. The README links to it near the top; the site links back to the repo.

### Upgrade notes for the first public release

The first public release is the first signed one, so its notes are read by two groups: new users, and people moving from the private, unsigned builds (1.9.1 and earlier, or 1.10.0). Write them as a `### Upgrading` part of that release's `CHANGELOG.md` section, which `make release` also uses as the GitHub release text. Add a short "Upgrading from an earlier version" section to `docs/guide/installation.md` that stays after the release. Cover:

- [ ] **macOS 13.3 or later** is required ([0008](../decisions/0008-macos-13-3-is-the-minimum.md)); 13.0–13.2 must update macOS first.
- [ ] **The app is about 8 MB larger**: the Mermaid and KaTeX libraries, shipped in the app and in its QuickLook extension ([0005](../decisions/0005-mermaid-and-katex-are-vendored-and-lazy-loaded.md)).
- [ ] **Set "Always Open With" again**, then run **`qlmanage -r`**. Builds up to 1.9.1 had no bundle identifier; from 1.10 the app has one ([0009](../decisions/0009-a-bundle-identifier-and-a-preferences-migration-where-the-legacy-domain-wins.md)), and a signed build is new to Launch Services too. Finder may keep the old handler for `.md`, and the spacebar preview may show raw text or an old rendering until QuickLook's cache is reset. Link the existing steps in [Troubleshooting → QuickLook preview doesn't work](../guide/troubleshooting.md#quicklook-preview-doesnt-work) rather than repeating them. **Unverified:** whether the handler actually resets on upgrade. Check by upgrading a Mac from 1.9.1 to the release candidate, and drop the step if it doesn't.
- [ ] **Settings and favorites carry over** automatically (the preferences migration); a language override may apply only from the second launch.
- [ ] **New behavior:** windows and documents reopen at launch (on by default; Settings → General) ([0010](../decisions/0010-session-restore-on-by-default-in-a-separate-restore-window-group.md)).
- [ ] **No more Gatekeeper workaround** for signed releases, and updates arrive through the app (Sparkle). The old unsigned build can't update itself to the signed one: download it once by hand.

### After the switch

- [ ] Check as a signed-out visitor (a private browser window): the README renders, the release downloads, the website's download link works, and Sparkle's feed URL returns the appcast.
- [ ] Update the [signing plan](signing-and-updates.md)'s Hosting section if the public repo is what made the feed reachable.
- [ ] Delete this plan and its README row; record the hosting and cask decisions in `docs/decisions/` if they weren't recorded when made.

## Website hosting

Not decided here; it needs the maintainer's accounts. The options:

| Option | When | Needs |
|---|---|---|
| GitHub Pages | after the repo is public | an Actions workflow running `make website`; free |
| Cloudflare Pages or Netlify | now, with the repo private | an account connected to the private repo; free tiers; build command `make website SITE_URL=…` with both tools installed in the build image |

A site published while the repo is private links downloads to `releases/latest`, which only signed-in collaborators can open. So publishing before going public only makes sense if downloads are hosted publicly too. The [signing plan](signing-and-updates.md#hosting) faces the same choice for the update feed; decide both together. A custom domain is another open question for the maintainer.

### Which commit the site is built from

The site stays in this repo ([0014](../decisions/0014-the-website-is-built-from-the-repo-s-docs-with-hugo.md)): it's built from the guide, samples, changelog and screenshots, which change in the same commits as the features they describe. So a site built from `main` documents features the latest release doesn't have yet. Whichever hosting is chosen:

- [ ] **Publish on release, from the release tag:** the deploy runs when `make release` pushes `v<version>` (a GitHub Actions workflow on tag push, or the host's "deploy on tag" setting), building that tag, not `main`.
- [ ] **A site-only fix between releases** (a typo, the home page wording) is published by hand with a manually triggered deploy (`workflow_dispatch`, or the host's redeploy button) of `main`, when `main` has no docs for unreleased features; otherwise it waits for the next release.
- [ ] Record the hosting and this deploy rule in one decision record (0014 left hosting open).

## Open questions

- The repo's public name (`markraw-app` or `markraw`).
- The first public version number: the next minor after 1.10, or 2.0 to mark signing, auto-updates and going public. It changes nothing in the steps.
- Submitting to `homebrew/cask` (needs notability: stars, forks, watchers; check Homebrew's current rules).
- A custom domain for the website.
- Website search: a client-side search index for the ~12 guide pages. Left out for now; adding it later is self-contained.
