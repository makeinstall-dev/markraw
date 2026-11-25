# Plan: auto-updates

Ship Markraw updating itself through Sparkle, so users get new versions without downloading them by hand.

Signing and notarization, the first half of this plan, are done: release builds are signed with a Developer ID ([0021](../decisions/0021-releases-are-signed-with-a-developer-id-that-stays-out-of-the-repository.md)) and notarized ([0022](../decisions/0022-releases-are-notarized-and-checked-with-gatekeeper-before-they-ship.md)). What's left is Sparkle.

**Status:** blocked. It needs the Sparkle update-signing key, and a decision on where updates are hosted (see [Hosting](#hosting)).

## Waiting on the maintainer

Only the maintainer can do these:

- [ ] **Create the Sparkle update-signing key** with `make sparkle-keys`. Put the printed public key in `project.yml` (`SPARKLE_PUBLIC_ED_KEY`) and run `make generate`.
- [ ] **Back up the Sparkle private key** with `make sparkle-export-key`, store it in a password manager, and delete the exported file. If this key is lost, installed copies can never verify another update.
- [ ] **Decide where updates are hosted** (below).

## Hosting

The feed is configured as a release asset: `SPARKLE_FEED_URL` is `https://github.com/makeinstall-dev/markraw/releases/latest/download/appcast.xml` once the repo is in the `makeinstall-dev` organization ([0023](../decisions/0023-the-repo-the-tap-and-the-website-live-under-the-makeinstall-dev-organization.md)). The `feat/auto-updates` branch still sets it to the repo's first address, `carlosrberto/markraw-app`; change it there when the branch is rebased onto `main`, since an installed copy keeps the feed URL it was built with (GitHub redirects the old address, but only for as long as no repo takes the old name). While the repo is private, that URL needs a GitHub login, so installed copies can't download the feed or the update zip. One of these has to be true before updates work:

- **The repo is public.** It lines up with going public, which comes after this plan ([going-public.md](going-public.md)).
- **The feed and zips are hosted somewhere public:** a public releases-only repo, Cloudflare R2 or Pages, or S3. This changes `SPARKLE_FEED_URL` and the upload step in the release flow.

## Already done

On branch `feat/auto-updates`, passing `make test` (441 tests) when it was last rebased, before the docs, screenshot, website and signing work landed on main:

- Sparkle 2.10.1 as a Swift package; the "Check for Updates…" menu item and an Updates section in Settings → General.
- `UpdateService.Configuration` gate: the updater is on only in release builds with an https feed and a non-empty public key. It's off by default, so builds and releases behave as before until the key is set.
- Updater state observed with a Combine publisher (no KVO closure, no concurrency warning).
- `make sparkle-keys`, `make sparkle-export-key` (with `sparkle_private_key` gitignored), `make appcast` (refuses to sign when the keychain key doesn't match `SPARKLE_PUBLIC_ED_KEY`, validates the XML with `xmllint`).

## Remaining work

- **Rebase** `feat/auto-updates` onto main, onto the signing that's there now. The branch has its own, older signing (a `TEAM_ID` make variable, a `release-app` target, a `scripts/notarize.sh` that takes `app|dmg` and a `markraw-notary` profile), written before the Apple Developer account existed and never run. Drop it in the rebase and keep main's: `SIGN_IDENTITY`, `TEAM_ID` and `NOTARY_PROFILE` in `Makefile.local`, `SIGN_ARGS`, `notarize-app`, `make package`, `scripts/notarize.sh <app or dmg> <profile>` and `scripts/check-release.sh`. Main's `package-zip` already uses `ditto -c -k --sequesterRsrc --keepParent`, as the branch does.
- **Sparkle's helpers and the signature.** Xcode signs the embedded `Sparkle.framework` but leaves the helpers inside it (`Installer.xpc`, `Downloader.xpc`, `Autoupdate`, `Updater.app`) with Sparkle's own signature, which notarization rejects. The branch's `notarize.sh` re-signs them inside out, then the app. Move that into a step of its own that runs between `build-release` and `notarize-app`, only when the framework is there. `scripts/check-release.sh` already fails a release in which any executable isn't signed by the app's team with the hardened runtime, so it will catch a helper that was missed.
- **Entitlements under the hardened runtime.** Markraw without Sparkle needs none ([0021](../decisions/0021-releases-are-signed-with-a-developer-id-that-stays-out-of-the-repository.md)). Check what Sparkle needs in an unsandboxed app (its documentation says none), and record it if that changes.
- **A Sparkle key needs a signed release:** keep the branch's refusal to build a release with `SPARKLE_PUBLIC_ED_KEY` set and no `SIGN_IDENTITY`, so updates can't ship ad hoc signed.
- **Automatic checks:** the Settings caption says Markraw checks once a day, but `SUEnableAutomaticChecks` isn't set, so checks start off and Sparkle asks on the second launch. Set it on by default, or reword the caption.
- **Release flow order:** check that `make prepare` / `make release` sign the update zip, generate `appcast.xml`, and upload it as a release asset after the zip and DMG, in the right order, and that `make undo-release` also removes it. The update zip must be the one made from the stapled app.
- **Homebrew cask** (when the going-public plan adds one): `auto_updates true`, so Homebrew doesn't fight Sparkle.
- **Docs:** the user guide (checking for updates, the Settings section) and `AGENTS.md`.

## End-to-end test

Before relying on it:

1. Build, sign, notarize and install version N with the updater on.
2. Publish version N+1 to the feed (a test feed is fine).
3. In the installed N, use "Check for Updates…": the update downloads, its signature verifies, it installs, and the app relaunches as N+1.
4. Check that settings, favorites, the saved session and the QuickLook extension survive the update.
5. Check that `make check-release` passes on the zip and the DMG, and that a fresh download opens without the Gatekeeper warning.

## Notes

- **Bootstrapping:** only versions that include Sparkle can update themselves. Everyone on an earlier version installs the first Sparkle release by hand, once. Say so in that release's notes.
- **Decisions to record** when this ships (in `docs/decisions/`): the feed is a release asset, so an update only appears once a release is published; an updater key can't ship without Developer ID signing and notarization; the update key is EdDSA, kept in the keychain and backed up outside the repo.
