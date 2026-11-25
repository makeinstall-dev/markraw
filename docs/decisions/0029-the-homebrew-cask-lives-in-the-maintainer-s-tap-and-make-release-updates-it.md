# 0029. The Homebrew cask lives in the maintainer's tap and make release updates it

- Status: accepted
- Date: 2026-11-25

## Context

Many Mac users install apps with Homebrew. A cask is the Homebrew
recipe for an app: where to download it, its checksum, what to copy into
Applications and what to delete on `brew uninstall --zap`.
[0023](0023-the-repo-the-tap-and-the-website-live-under-the-makeinstall-dev-organization.md)
names the tap, `makeinstall-dev/homebrew-tap` (tap name
`makeinstall-dev/tap`). Homebrew's own `homebrew/cask` accepts only apps
that meet its notability rules, which a new app doesn't.

A cask quarantines what it downloads, so the app inside has to pass
Gatekeeper: signed with a Developer ID and notarized
([0021](0021-releases-are-signed-with-a-developer-id-that-stays-out-of-the-repository.md),
[0022](0022-releases-are-notarized-and-checked-with-gatekeeper-before-they-ship.md)).
Sparkle updates the installed app in place
([0024](0024-sparkle-updates-the-app-only-in-release-builds-with-a-key-and-an-https-feed.md)),
so Homebrew must not replace it on its own schedule.

## Decision

- **Where:** `Casks/markraw.rb` in `makeinstall-dev/homebrew-tap`. The
  install command is `brew install --cask makeinstall-dev/tap/markraw`.
  Homebrew 7 loads casks only from taps the user trusts, and an install
  by that fully qualified name trusts the cask as it installs it
  (`Homebrew::Trust.trust_fully_qualified_items!`), so the command needs
  no `brew tap` or `brew trust` before it.
- **Generated, not edited:** `scripts/cask.sh <tag> [zip]` prints the
  cask. With a zip it hashes that file; without one it downloads the
  release's zip with `gh` and hashes it.
- **The zip, not the DMG:** the cask downloads `Markraw-<version>.zip`,
  the file the Sparkle feed points at
  ([0025](0025-the-update-feed-is-an-asset-of-the-latest-github-release.md)),
  so both install paths ship the same stapled app, and Homebrew unpacks it
  without mounting a disk image.
- **Stanzas:**
  - `url` on the release asset, with `verified: "github.com/makeinstall-dev/markraw/"`,
    which Homebrew's audit requires when the download's domain differs
    from `homepage` (`https://markraw.makeinstall.dev/`).
  - `auto_updates true`: `brew upgrade` leaves the app to Sparkle
    unless the user passes `--greedy`.
  - `livecheck` reads the Sparkle feed (`strategy :sparkle, &:short_version`),
    so it reports the version installed copies are offered.
  - `depends_on macos: :ventura`. Cask syntax names major versions only;
    Homebrew 7 deprecates the `">= :ventura"` string form, and the bare
    symbol means that version or later. macOS 13.0 to 13.2 can install
    the cask, though Markraw needs 13.3
    ([0008](0008-macos-13-3-is-the-minimum.md)), so `caveats` says so.
  - `zap trash:` lists only paths seen on a Mac that has run Markraw,
    each tied to what writes it: the preferences domain and the legacy
    `Markraw` one ([0009](0009-a-bundle-identifier-and-a-preferences-migration-where-the-legacy-domain-wins.md));
    `~/Library/Caches`, `~/Library/HTTPStorages` and `~/Library/WebKit`
    under the bundle identifier (WebKit and URL loading; Sparkle keeps
    its downloads in `Caches/<bundle id>/org.sparkle-project.Sparkle`,
    `SPULocalCacheDirectory` in Sparkle 2.10) and under `Markraw`
    (builds before 1.10 had no bundle identifier, so the process name was
    used); the QuickLook extension's sandbox container and its
    `Application Scripts` folder. `~/Library/Saved Application State`
    isn't listed: no `.savedState` folder was found. With *Reopen windows
    and documents at launch* on (the default) the app turns AppKit's window
    restoration off; with it off AppKit may write one, which can be added
    once seen ([0010](0010-session-restore-on-by-default-in-a-separate-restore-window-group.md)).
  - **No `binary` stanza** for the `markraw` command. The app has no
    command-line file in its bundle: `CLIInstaller` writes a script it
    holds as a string to `/usr/local/bin/markraw`, with an administrator
    password, when the user asks for it. There is nothing for the cask to
    link, and a second copy from Homebrew would sit beside that one, with
    `PATH` order deciding which runs. `caveats` says how to remove it from Settings before uninstalling.
- **Publishing:** `make release`, after `gh release create` succeeds,
  writes the cask into `$(TAP)/Casks/markraw.rb` (`TAP ?= ../homebrew-tap`)
  from the local zip it just uploaded, commits `markraw <version>` in the
  tap and pushes it. Before tagging, it stops if the tap has uncommitted
  changes or can't fast-forward, so a release doesn't stop halfway on the
  tap. Without a clone at `TAP` it skips the step and says so. If the
  cask step fails after publishing, the local zip is kept and
  `make release-cask` runs that step alone. `make undo-release` reverts
  the tap's last commit if it is `markraw <version>`, and pushes it.
  The step is a Makefile macro, not a recursive `make`, so `make -n release`
  stays a dry run.

## Alternatives

- **`homebrew/cask`:** later, if Markraw meets its notability rules. It
  would make the install command `brew install --cask markraw`, and
  Homebrew's own bot would bump the version.
- **A cask committed in this repository**, as a one-file tap: Homebrew
  would tap the app's whole repository, and the cask would have to be
  committed before its release exists.
- **The DMG as the download:** works, but it's a second file to keep in
  step with the feed, and Homebrew has to mount it.
- **Adding a `markraw` script to the bundle and a `binary` stanza:** it
  would give Homebrew users the command without a password, but in
  Homebrew's `bin` (`/opt/homebrew/bin` on Apple silicon) beside the
  app's own copy in `/usr/local/bin`. Worth reconsidering together with
  how the app installs the command.

## Consequences

- A release reaches Homebrew users when `make release` pushes the tap,
  right after the GitHub release. Installed copies then update through
  Sparkle, and `brew` records the new version only on `brew upgrade --greedy`.
- The cask can't be installed while the repository is private: Homebrew
  downloads the zip without a GitHub login.
- `brew audit --cask --strict` needs the cask in a tap; its online checks
  (download, signature, minimum macOS read from the app, livecheck) can
  run only once the repository is public.
- A file the app starts writing under `~/Library` later has to be added
  to the `zap` list in `scripts/cask.sh`.
