# Plan: signing, notarization and auto-updates

Ship Markraw signed with a Developer ID, notarized, and updating itself through Sparkle, so users don't need the Gatekeeper workaround and get new versions without downloading them by hand. This is task F of the [roadmap](roadmap-to-public-release.md).

**Status:** blocked. It needs a paid Apple Developer account, and a decision on where updates are hosted (see [Hosting](#hosting)).

## Waiting on the maintainer

Only the account owner can do these:

- [ ] **Join the Apple Developer Program** ($99/year) at developer.apple.com.
- [ ] **Create a "Developer ID Application" certificate** in the login keychain: Xcode → Settings → Accounts → Manage Certificates → + → Developer ID Application.
- [ ] **Note the Team ID** (developer.apple.com → Membership). Releases take it as `TEAM_ID=…`.
- [ ] **Store notary credentials** under the profile name the scripts expect: `xcrun notarytool store-credentials markraw-notary --apple-id … --team-id … --password <app-specific password from appleid.apple.com>`.
- [ ] **Create the Sparkle update-signing key** with `make sparkle-keys`. Put the printed public key in `project.yml` (`SPARKLE_PUBLIC_ED_KEY`) and run `make generate`.
- [ ] **Back up the Sparkle private key** with `make sparkle-export-key`, store it in a password manager, and delete the exported file. If this key is lost, installed copies can never verify another update.
- [ ] **Decide where updates are hosted** (below).

## Hosting

The feed is configured as a release asset: `SPARKLE_FEED_URL` is `https://github.com/carlosrberto/markraw-app/releases/latest/download/appcast.xml`. While the repo is private, that URL needs a GitHub login, so installed copies can't download the feed or the update zip. One of these has to be true before updates work:

- **The repo is public.** The simplest option, and it lines up with going public, which comes after this plan in the roadmap.
- **The feed and zips are hosted somewhere public:** a public releases-only repo, Cloudflare R2 or Pages, or S3. This changes `SPARKLE_FEED_URL` and the upload step in the release flow.

## Already done

On branch `feat/auto-updates`, passing `make test` (441 tests) when it was last rebased, before the docs, screenshot and website work landed on main:

- Sparkle 2.10.1 as a Swift package; the "Check for Updates…" menu item and an Updates section in Settings → General.
- `UpdateService.Configuration` gate: the updater is on only in release builds with an https feed and a non-empty public key. It's off by default, so builds and releases behave as before until the key is set.
- Updater state observed with a Combine publisher (no KVO closure, no concurrency warning).
- Developer ID signing with hardened runtime and timestamps when `TEAM_ID` is set; `scripts/notarize.sh` signs, notarizes and staples the app and the DMG, re-signing Sparkle's helpers.
- `make release-app` / `make dist` refuse a Sparkle key without `TEAM_ID`, so updates can't ship ad-hoc signed.
- `make sparkle-keys`, `make sparkle-export-key` (with `sparkle_private_key` gitignored), `make appcast` (refuses to sign when the keychain key doesn't match `SPARKLE_PUBLIC_ED_KEY`, validates the XML with `xmllint`).
- The distribution zip uses `ditto -c -k --sequesterRsrc --keepParent`.

## Remaining work

- **Rebase** `feat/auto-updates` onto main.
- **Automatic checks:** the Settings caption says Markraw checks once a day, but `SUEnableAutomaticChecks` isn't set, so checks start off and Sparkle asks on the second launch. Set it on by default, or reword the caption.
- **Release flow order:** check that `make prepare` / `make release` sign the update zip, generate `appcast.xml`, and upload it as a release asset after the zip and DMG, in the right order, and that `make undo-release` also removes it.
- **Homebrew cask** (when the going-public plan adds one): `auto_updates true`, so Homebrew doesn't fight Sparkle.
- **Docs:** README and user guide installation sections (no more Gatekeeper workaround once notarized), and `AGENTS.md`.

## End-to-end test

Before relying on it:

1. Build, sign, notarize and install version N with the updater on.
2. Publish version N+1 to the feed (a test feed is fine).
3. In the installed N, use "Check for Updates…": the update downloads, its signature verifies, it installs, and the app relaunches as N+1.
4. Check that settings, favorites, the saved session and the QuickLook extension survive the update.
5. Check that `spctl -a -vv` accepts both the app and the DMG, and that a fresh download opens without the Gatekeeper warning.

## Notes

- **Bootstrapping:** only versions that include Sparkle can update themselves. Everyone on 1.10.0 or earlier installs the first Sparkle release by hand, once. Say so in that release's notes.
- **Decisions to record** when this ships (decision records, task A): the feed is a release asset, so an update only appears once a release is published; an updater key can't ship without Developer ID signing and notarization; the update key is EdDSA, kept in the keychain and backed up outside the repo.
