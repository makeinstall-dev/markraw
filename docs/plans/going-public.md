# Plan: going public

Make the Markraw repository public and ship the first public release: a repo that explains itself, a Homebrew cask, the website as the landing page, and upgrade notes for people coming from the private builds. It comes after signing ([signing-and-updates.md](signing-and-updates.md)) and the website (built in `website/`, [0014](../decisions/0014-the-website-is-built-from-the-repo-s-docs-with-hugo.md); published by [website-hosting.md](website-hosting.md)).

**Status:** in progress. The first public version is 1.14.0 (decided 2026-11-28); the earlier releases and their unsigned downloads stay as they are. Release builds are signed and notarized ([0021](../decisions/0021-releases-are-signed-with-a-developer-id-that-stays-out-of-the-repository.md), [0022](../decisions/0022-releases-are-notarized-and-checked-with-gatekeeper-before-they-ship.md)), the updater is merged and its key is set ([signing-and-updates.md](signing-and-updates.md)), and the cask is in place ([0029](../decisions/0029-the-homebrew-cask-lives-in-the-maintainer-s-tap-and-make-release-updates-it.md)). What's left is the maintainer's steps below, the first public release and the checks after it. No signed version has been published yet.

No release is made before the switch: the next release is the first public one, made right after it, with the update key set ([signing-and-updates.md → Order](signing-and-updates.md#order)).

## Why after signing

- An unsigned app needs the Gatekeeper workaround (*Open Anyway*, or `xattr -dr com.apple.quarantine`) on every download. That's acceptable for a private beta, but a poor first impression for a public one.
- **A Homebrew cask quarantines what it downloads**, unlike a formula, which installs a binary Homebrew doesn't quarantine. So an unsigned cask hits the same Gatekeeper wall. Homebrew has also been tightening its rules for apps that fail Gatekeeper; check its current cask documentation before relying on this.
- Sparkle's update feed is a release asset. It only becomes reachable by installed copies when the repo is public, or when the feed is hosted elsewhere ([signing-and-updates.md](signing-and-updates.md#hosting)).

## Waiting on the maintainer

Only the account owner can do these:

- [x] **Decide the repo's public name** (2026-11-22: renamed from `markraw-app` to `markraw`, before going public, so no public link or installed copy ever used the old name; GitHub redirects the old URLs).
- [x] **Transfer the repo to the `makeinstall-dev` organization** (2026-11-25: done; the clone points at `makeinstall-dev/markraw`, and the release account has admin on it) ([0023](../decisions/0023-the-repo-the-tap-and-the-website-live-under-the-makeinstall-dev-organization.md)): repo → **Settings** → *Danger Zone* → **Transfer ownership** → `makeinstall-dev`. Right after, merge the branch that points the repo's links at `makeinstall-dev/markraw`, and point your clone at the new address (`git remote set-url origin https://github.com/makeinstall-dev/markraw.git`). GitHub redirects the old URLs. Check that the `gh` account `make release` uses (`GH` in `Makefile.local`) can create releases in the organization's repo.
- [x] **Move the tap to the organization** (2026-11-25: done; `../homebrew-tap` points at `makeinstall-dev/homebrew-tap`; the old address redirects, so existing installs keep updating): transfer `carlosrberto/homebrew-tap` to `makeinstall-dev` the same way, so the tap is `makeinstall-dev/tap`. The checkout stays at `../homebrew-tap`; update its remote. Formulas already in it move with it; people who tapped `carlosrberto/tap` keep working through GitHub's redirect.
- [x] **Decide what to do about commit metadata** (2026-11-28: `main` and the release tags were rewritten with `git filter-repo` so every author, committer and tagger uses the maintainer's GitHub noreply address; dates, messages and trees are unchanged, every commit id changed).
- [x] **Force-push the rewritten history** (2026-11-28: `main` and the tags). The read-only pull request refs `refs/pull/1/head` and `refs/pull/2/head` still hold the commits from before the rewrite; the maintainer decided to leave them (only GitHub Support could remove them).
- [x] **Flip the visibility** (2026-11-28): `gh repo edit makeinstall-dev/markraw --visibility public --accept-visibility-change-consequences` (with the account `make release` uses, which needs admin rights on the organization's repo), once everything in [Before the switch](#before-the-switch) is checked.
- [ ] **Upload the social preview image** (Settings → General → Social preview). GitHub's UI only; `gh` can't set it. Upload `build/social-preview.png`, written by `make social-preview` (the website's link-preview image, 1200×630).
- [x] **Turn on private vulnerability reporting** (2026-11-28, defaults kept) (Settings → Code security), so `SECURITY.md` can point to it.
- [x] **Decide hosting** for the website (2026-11-22: GitHub Pages; 2026-11-25: at `markraw.makeinstall.dev`, [website-hosting.md](website-hosting.md), [0023](../decisions/0023-the-repo-the-tap-and-the-website-live-under-the-makeinstall-dev-organization.md)). Downloads stay on GitHub releases, public with the repo.

## Steps

### Before the switch

- [x] **Scan the whole history for secrets** (done 2026-11-12: gitleaks over every branch's 290 commits and the untracked files found nothing, no commit ever touched a `sparkle_private_key`; semgrep's Swift, JavaScript, secrets and security-audit packs flagged only the website's templates, where the one real issue, `javascript:` Markdown links, now fails the build). Rerun before the switch if much has changed: `gitleaks git . --log-opts="--all" --redact` (`brew install gitleaks`) and `semgrep scan --metrics=off --config p/swift --config p/javascript --config p/secrets --config p/security-audit --exclude Markraw/Resources/vendor --exclude '*.min.js' --exclude website/public .`. Rerun 2026-11-28, after the email rewrite: gitleaks over all 617 commits of every local ref found nothing (its only working-tree hits are in Xcode's build data under the gitignored `build/`); semgrep again flagged only the website's templates; no mention of the maintainer's employer or its projects in the files, the history, commit and tag messages, release notes, pull requests or the pull request refs. Anything found in history gets rotated, not just deleted; `sparkle_private_key` (auto-updates branch) must never be committed.
- [x] **Read the tree as a stranger would** (done 2026-11-12): no personal paths or TODOs; the bundle ids, copyright and repo links are public by design; `make release`'s default `gh` account moved to a gitignored `Makefile.local`. Before the switch, reread this plan's tap notes, which name the maintainer's other projects. `docs/plans/` and `docs/decisions/` stay public by design.
- [x] `README.md` (90bb113): lead with the website's positioning line ("a native Markdown workspace for your repos and docs folders"), keep the screenshot and feature list, link the website. (The first-launch Gatekeeper note is gone: the README now says releases are signed.) It now also links the guide's upgrade section and `SECURITY.md`; the shortcuts, command-line and tech-stack sections moved out (the guide and `CONTRIBUTING.md` cover them). Every repo-relative link resolves; the website links can't be checked until the site is live.
- [x] `SECURITY.md` (done 2026-11-12; its reply-time line, "within a week", is the maintainer's to confirm): how to report privately (GitHub's private vulnerability reporting) and what's in scope. The interesting surface is rendering untrusted Markdown; link [0006](../decisions/0006-csp-inline-scripts-and-the-assets-host-never-unsafe-eval.md) and [0004](../decisions/0004-the-readable-root-is-limited-to-the-folders-the-user-opened.md). Add it to `project.yml`'s `fileGroups`.
- [x] `CONTRIBUTING.md` checked against `AGENTS.md`: build steps, the file tables, `make test`, Conventional Commits and the hooks, linear history, the docs rules, and links to the decision records. `AGENTS.md` stays the reference; `CONTRIBUTING.md` points to it.
- [x] **Issue templates** (done 2026-11-14): `.github/ISSUE_TEMPLATE/` has a bug report form (Markraw and macOS versions, steps, expected, actual, optional Markdown) and a feature request form; blank issues are allowed and the chooser links to private vulnerability reporting.

### About and topics

- [x] **Description and topics** (set 2026-11-12 with `gh repo edit`):
  - **Description** (set 2026-11-28): "A free, open-source Markdown viewer and editor for macOS: GitHub-style rendering with Mermaid diagrams, math and alerts, Finder previews, and PDF/HTML export." It keeps "viewer" and "macOS", the words people search GitHub with, while the website says "A Markdown reader and editor for your Mac".
  - **Topics:** `markdown`, `markdown-viewer`, `markdown-editor`, `markdown-preview`, `macos`, `macos-app`, `swift`, `swiftui`, `quicklook`, `quicklook-plugin`, `mermaid`, `katex`, `math`, `gfm`, `github-flavored-markdown`, `cli`, `open-source`.
- [x] **Website** (2026-11-28, set while the site wasn't live yet): set the repo's website field to `https://markraw.makeinstall.dev`, once the site is live.

### Homebrew cask

**Decided** ([0029](../decisions/0029-the-homebrew-cask-lives-in-the-maintainer-s-tap-and-make-release-updates-it.md)): the cask is `Casks/markraw.rb` in the maintainer's tap, `makeinstall-dev/homebrew-tap` (checked out at `../homebrew-tap`; [0023](../decisions/0023-the-repo-the-tap-and-the-website-live-under-the-makeinstall-dev-organization.md)), so `brew install --cask makeinstall-dev/tap/markraw` works. Submitting to Homebrew's official `homebrew/cask` comes later, if Markraw meets its notability rules. That's an open question, not a step.

- [x] `scripts/cask.sh <tag> [zip]` prints the cask for a release (1e4b8b5): the zip's URL and sha256, `name`, `desc`, `homepage`, a Sparkle `livecheck`, `auto_updates true`, `depends_on macos: :ventura` (Homebrew 7 deprecates the `">= :ventura"` form; `caveats` names 13.3), `app "Markraw.app"`, `zap trash:` with the paths found on a Mac that ran Markraw (no `Saved Application State`: none was there), and `caveats` on removing the `markraw` command from Settings. No `binary` stanza: the command isn't in the bundle. 0029 has the reasons.
- [x] `make release` writes the cask into `$(TAP)/Casks/markraw.rb`, commits `markraw <version>` in the tap and pushes it; `make undo-release` reverts that commit; without a tap clone the step is skipped with a message (1e4b8b5). Also fixed: `make release` didn't parse, with or without the update key, because a comma in the appcast check's message split its `$(if)` (3be524b).
- [x] `ruby -c`, `brew style --cask` and `brew audit --cask --strict` (offline, in a throwaway tap) pass on the cask generated for v1.13.0.
- [ ] After the first public release: `brew audit --cask --strict --online makeinstall-dev/tap/markraw` (download, signature, the minimum macOS read from the app, livecheck), and a real `brew install --cask makeinstall-dev/tap/markraw` on a Mac without Markraw. Check the app opens with only the first-launch question, and `brew uninstall --cask --zap markraw` removes the `zap` paths.
- [x] Docs: the install page (`docs/guide/installation.md`) gets the Homebrew line first; the website's download page and the README show it (0acee48).

### Landing page

- [ ] The website (`website/`, see [website-hosting.md](website-hosting.md)) is published and is the repo's homepage. The README links to it near the top; the site links back to the repo.

### Upgrade notes for the first public release

The first public release is the first signed one, so its notes are read by two groups: new users, and people moving from the private, unsigned builds (1.9.1 and earlier, or 1.10.0). Write them as a `### Upgrading` part of that release's `CHANGELOG.md` section, which `make release` also uses as the GitHub release text. Add a short "Upgrading from an earlier version" section to `docs/guide/installation.md` that stays after the release. The guide section is written (90bb113); the `CHANGELOG.md` part can only be added once `make prepare` has written the release's section, so it's drafted [below](#draft-for-the-changelog). Cover:

- [x] **macOS 13.3 or later** is required ([0008](../decisions/0008-macos-13-3-is-the-minimum.md)); 13.0–13.2 must update macOS first.
- [x] **The app is about 8 MB larger**: the Mermaid and KaTeX libraries, shipped in the app and in its QuickLook extension ([0005](../decisions/0005-mermaid-and-katex-are-vendored-and-lazy-loaded.md)).
- [ ] **Set "Always Open With" again**, then run **`qlmanage -r`**. Builds up to 1.9.1 had no bundle identifier; from 1.10 the app has one ([0009](../decisions/0009-a-bundle-identifier-and-a-preferences-migration-where-the-legacy-domain-wins.md)), and a signed build is new to Launch Services too. Finder may keep the old handler for `.md`, and the spacebar preview may show raw text or an old rendering until QuickLook's cache is reset. Link the existing steps in [Troubleshooting → QuickLook preview doesn't work](../guide/troubleshooting.md#quicklook-preview-doesnt-work) rather than repeating them. **Unverified:** whether the handler actually resets on upgrade. Check by upgrading a Mac from 1.9.1 to the release candidate, and drop the step if it doesn't. Until then, the guide (90bb113) and the draft below word it as a condition ("if Finder opens Markdown files in another app…").
- [x] **Settings and favorites carry over** automatically (the preferences migration); a language override may apply only from the second launch.
- [x] **New behavior:** windows and documents reopen at launch (on by default; Settings → General) ([0010](../decisions/0010-session-restore-on-by-default-in-a-separate-restore-window-group.md)).
- [x] **No more Gatekeeper workaround** for signed releases, and updates arrive through the app (Sparkle). The old unsigned build can't update itself to the signed one: download it once by hand. If auto-updates don't ship in that release, drop "From then on, updates arrive through the app" from the guide and the draft.

Checked against the code: 1.9.1's `project.yml` targets macOS 13.0 and 1.10.0's 13.3; `vendor/` is 4.0 MB and both the app and the QuickLook extension include it (`project.yml`), 0005 says about 8 MB; the vendored libraries, the bundle identifier and session restore all arrived in 1.10.0, so the 1.9.1-only items list them; the setting's label is Settings → General → *Reopen windows and documents at launch*, on by default (`SettingsView.swift`, `SettingsStore`); the second-launch language note is 0009's.

#### Draft for the changelog

`make prepare` writes the release's section from the commit subjects, which for 1.14.0 is about 40 lines, most of them plan updates and some naming the old `markraw.app` address. For the first public release, replace everything under the `## [1.14.0] - <date>` line that `make prepare` wrote with the text below, then run `make appcast` (the update feed's notes are copied from `CHANGELOG.md` when `make prepare` runs, so they'd keep the long version) and `git commit --amend --no-edit` (the commit stays `chore(release): v1.14.0`), then `make release`. Links are absolute, since the GitHub release and the update window show the same text. Later releases keep the generated sections.

```markdown
The first public release of Markraw, and the first one signed by its developer and notarized by Apple.

### Features

- **Updates:** Markraw checks for a new version once a day and asks before installing it. You can also check any time with Markraw > Check for Updates…, and turn off the daily check in Settings > General > Updates.
- **Signed and notarized:** macOS opens Markraw without the extra steps older versions needed.
- **Homebrew:** install Markraw with `brew install --cask makeinstall-dev/tap/markraw`.
- **Website:** the user guide, a gallery of what Markraw renders, and the download are at [markraw.makeinstall.dev](https://markraw.makeinstall.dev).

### Bug Fixes

- On macOS 26, the sidebar's color no longer shows through the title bar after you resize the window.

### Upgrading

This is the first version signed by its developer and checked by Apple, so macOS opens it without the steps older versions needed. Versions 1.13.0 and earlier can't update themselves to it: download it once by hand and replace the copy in Applications. From then on, updates arrive through the app.

If you're upgrading from 1.9.1 or earlier:

- macOS 13.3 or later is required. On macOS 13.0 to 13.2, update macOS first.
- The app is about 8 MB larger: it now includes what it needs to show diagrams and math, in the app and in its Finder preview.
- Your settings and favorites carry over. A language you chose in Settings may apply only from the second time you open Markraw.
- Markraw now reopens your windows, folders and tabs at launch. To turn this off: Settings > General > Reopen windows and documents at launch.
- If double-clicking a Markdown file opens another app, or pressing Space in Finder shows plain text or an older look, follow [QuickLook preview doesn't work](https://markraw.makeinstall.dev/docs/troubleshooting/#quicklook-preview-doesnt-work).

More in [Upgrading from an earlier version](https://markraw.makeinstall.dev/docs/installation/#upgrading-from-an-earlier-version).

### Internal improvements

- Release builds are signed, notarized and checked with Gatekeeper, and publishing a release also updates the update feed, the Homebrew cask and the website.
```

### After the switch

- [ ] Check as a signed-out visitor (a private browser window): the README renders, the release downloads, the website's download link works, and Sparkle's feed URL returns the appcast.
- [ ] Update the [signing plan](signing-and-updates.md)'s Hosting section if the public repo is what made the feed reachable.
- [ ] Delete this plan and its README row; record the hosting and cask decisions in `docs/decisions/` if they weren't recorded when made.

## Website hosting

In [website-hosting.md](website-hosting.md): GitHub Pages at `markraw.makeinstall.dev`, deployed from each release tag. It goes live after the switch to public.

## Open questions

- Submitting to `homebrew/cask` (needs notability: stars, forks, watchers; check Homebrew's current rules).
- Website search: a client-side search index for the ~12 guide pages. Left out for now; adding it later is self-contained.
