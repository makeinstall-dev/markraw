# Plan: auto-updates

Ship Markraw updating itself through Sparkle, so users get new versions without downloading them by hand.

Signing and notarization, the first half of this plan, are done: release builds are signed with a Developer ID ([0021](../decisions/0021-releases-are-signed-with-a-developer-id-that-stays-out-of-the-repository.md)) and notarized ([0022](../decisions/0022-releases-are-notarized-and-checked-with-gatekeeper-before-they-ship.md)). What's left is Sparkle.

**Status:** in progress. The updater and its release flow are merged and the update-signing key is set (2026-11-28), so release builds have the updater; updates reach installed copies only once the repo is public (see [Order](#order)), and no release is made before then.

## Waiting on the maintainer

Only the maintainer can do these:

- [x] **Create the Sparkle update-signing key** (2026-11-28) with `make sparkle-keys`. Put the printed public key in `project.yml` (`SPARKLE_PUBLIC_ED_KEY`) and run `make generate`.
- [x] **Back up the Sparkle private key** (2026-11-28) with `make sparkle-export-key`, store it in a password manager, and delete the exported file. If this key is lost, installed copies can never verify another update.
- [x] **Decide where updates are hosted** (2026-11-25: on the repo's GitHub releases, which become reachable when the repo goes public; below).

## Order

Decided 2026-11-25: the next release is the first public one, made after the repo goes public. In order:

1. **Merge this work at any time.** With `SPARKLE_PUBLIC_ED_KEY` empty, `UpdateService.Configuration` keeps the updater off: no checks, the menu item disabled, builds and releases unchanged. Neither the website nor a public repo is needed.
2. **Create the key and back it up** (*Waiting on the maintainer*) whenever convenient, before the first public release.
3. **No release with the key set while the repo is private.** Installed copies would fetch the feed from a private repo's release, which needs a GitHub login, so every check would fail until the switch. No release is planned before going public.
4. **Go public** ([going-public.md](going-public.md)), then **release the first public version** with the key set. It's the first version that can update itself; earlier versions install it by hand, once.
5. **End-to-end test** (below) with the release after that, the first one an installed copy can update to.

## Hosting

The feed is configured as a release asset: `SPARKLE_FEED_URL` is `https://github.com/makeinstall-dev/markraw/releases/latest/download/appcast.xml` ([0023](../decisions/0023-the-repo-the-tap-and-the-website-live-under-the-makeinstall-dev-organization.md), [0025](../decisions/0025-the-update-feed-is-an-asset-of-the-latest-github-release.md)). While the repo is private, that URL needs a GitHub login, so installed copies can't download the feed or the update zip. One of these has to be true before updates work:

- **The repo is public** (chosen). It lines up with going public, which comes after this plan ([going-public.md](going-public.md)).
- **The feed and zips are hosted somewhere public:** a public releases-only repo, Cloudflare R2 or Pages, or S3. This changes `SPARKLE_FEED_URL` and the upload step in the release flow.

## Done

The updater and its release flow are in place; until the key was set they were off:

- [x] Sparkle 2.10.1 as a Swift package; **Check for Updates…** in the app menu and an Updates section in Settings → General, behind `UpdateService.Configuration` (release build, https feed, non-empty key) ([0024](../decisions/0024-sparkle-updates-the-app-only-in-release-builds-with-a-key-and-an-https-feed.md)).
- [x] Rebased onto main's signing: the branch's own `TEAM_ID` variable, `release-app` target, `notarize.sh app|dmg` and `markraw-notary` profile are gone; main's `SIGN_IDENTITY`, `TEAM_ID`, `NOTARY_PROFILE`, `SIGN_ARGS`, `notarize-app` and `make package` are what runs.
- [x] Sparkle's helpers: `make sign-sparkle` (`scripts/sign-sparkle.sh`) re-signs them inside out with the Developer ID between `build-release` and `notarize-app`, then re-seals the app ([0028](../decisions/0028-sparkle-s-helpers-are-re-signed-inside-out-with-the-developer-id-before-notarization.md)).
- [x] Entitlements: none needed for Sparkle in an unsandboxed app under the hardened runtime; the evidence is in [0024](../decisions/0024-sparkle-updates-the-app-only-in-release-builds-with-a-key-and-an-https-feed.md).
- [x] A key needs a signed release: `check-update-signing` stops `dist`, `dmg`, `package` and `prepare` when the key is set without `SIGN_IDENTITY` and `NOTARY_PROFILE` ([0026](../decisions/0026-a-build-with-the-updater-on-ships-only-signed-with-a-developer-id-and-notarized.md)).
- [x] Automatic checks: `SUEnableAutomaticChecks` is on, so Markraw checks once a day as the Settings caption says.
- [x] Release flow: `make prepare` writes `appcast.xml` from the zip of the stapled app after `check-release`; `make release` uploads it after the zip and the DMG and refuses to run without it; `make undo-release` removes it ([0025](../decisions/0025-the-update-feed-is-an-asset-of-the-latest-github-release.md)). Checked with `make -n` and with `scripts/appcast.sh` against stand-in Sparkle tools.
- [x] The key's handling: `make sparkle-keys`, `make sparkle-export-key` ([0027](../decisions/0027-the-update-signing-key-is-eddsa-kept-in-the-keychain-and-backed-up-outside-the-repository.md)).
- [x] Docs: the user guide ([Updating Markraw](../guide/installation.md#updating-markraw), the Settings row) and `AGENTS.md`.
- [x] Homebrew cask: `auto_updates true`, so Homebrew doesn't fight Sparkle, and a `livecheck` on the Sparkle feed ([0029](../decisions/0029-the-homebrew-cask-lives-in-the-maintainer-s-tap-and-make-release-updates-it.md)).

## End-to-end test

Before relying on it:

1. Build, sign, notarize and install version N with the updater on.
2. Publish version N+1 to the feed (a test feed is fine).
3. In the installed N, use "Check for Updates…": the update downloads, its signature verifies, it installs, and the app relaunches as N+1.
4. Check that settings, favorites, the saved session and the QuickLook extension survive the update.
5. Check that `make check-release` passes on the zip and the DMG, and that a fresh download opens without the Gatekeeper warning.

## Notes

- **Bootstrapping:** only versions that include Sparkle can update themselves. Everyone on an earlier version installs the first Sparkle release by hand, once. Say so in that release's notes.
- **Decisions recorded:** [0024](../decisions/0024-sparkle-updates-the-app-only-in-release-builds-with-a-key-and-an-https-feed.md) to [0028](../decisions/0028-sparkle-s-helpers-are-re-signed-inside-out-with-the-developer-id-before-notarization.md).
