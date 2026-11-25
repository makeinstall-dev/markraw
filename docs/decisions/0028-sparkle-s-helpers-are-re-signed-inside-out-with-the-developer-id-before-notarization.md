# 0028. Sparkle's helpers are re-signed inside out with the Developer ID before notarization

- Status: accepted
- Date: 2026-11-25

## Context

`Sparkle.framework` carries four helpers: `Installer.xpc` and
`Downloader.xpc` (XPC services), `Autoupdate` (the tool that replaces the
app) and `Updater.app` (the progress window while it does). They come
signed ad hoc with the hardened runtime. Xcode re-signs the framework it
embeds with the release identity but not the helpers inside it
([Sandboxing](https://sparkle-project.org/documentation/sandboxing/),
"Code Signing": "If you `Code Sign on Copy` Sparkle.framework, Xcode will
re-sign Sparkle with your project's certificate but will not re-sign the
XPC Services and other helpers inside the framework"). Only Xcode's
Archive → Distribute App does that, and Markraw's releases are built with
`xcodebuild build` and `SIGN_ARGS`
([0021](0021-releases-are-signed-with-a-developer-id-that-stays-out-of-the-repository.md)).
Apple's notary service rejects an ad hoc signed executable, and
`scripts/check-release.sh` fails a release with any executable not signed
by the app's team with the hardened runtime and a timestamp
([0022](0022-releases-are-notarized-and-checked-with-gatekeeper-before-they-ship.md)).

## Decision

- `make sign-sparkle` runs `scripts/sign-sparkle.sh <app> <identity>`
  after `build-release` and before `notarize-app`, in `make dist`,
  `make dmg` and `make package` (so `make prepare`). It does nothing
  without `SIGN_IDENTITY` or when the app has no `Sparkle.framework`.
- It runs the commands of Sparkle's "Code Signing" section in its order,
  each with `--force --timestamp --options runtime --sign <identity>`:
  `Versions/B/XPCServices/Installer.xpc`, `Versions/B/XPCServices/Downloader.xpc`
  with `--preserve-metadata=entitlements` (the form for Sparkle 2.6 and
  later), `Versions/B/Autoupdate`, `Versions/B/Updater.app`, then the
  framework. Never `--deep`, which Sparkle's page warns against because
  the Downloader service may carry entitlements the others mustn't.
- The app is signed again last, with
  `--preserve-metadata=entitlements,requirements,flags`, since its seal
  covers the framework's signature, and verified with
  `codesign --verify --deep --strict`.
- The XPC services stay in the framework. Sparkle's page says a
  non-sandboxed app doesn't use them and may remove them in a post-install
  script ("Removing XPC Services"), but presents that as optional.

## Alternatives

- **Archive and export with Xcode** (Developer ID distribution), which
  signs the helpers: the release flow is command-line `xcodebuild build`
  and `make`, and an export adds a second build path to keep in step.
- **`codesign --deep` on the app**: signs everything with one set of
  options and entitlements, which Sparkle's documentation rules out.
- **Removing the XPC services** for a non-sandboxed app: less to sign and
  a smaller app, but a post-install script that edits a signed framework
  is one more step to keep right on each Sparkle upgrade, for a saving of
  a few hundred kilobytes.
- **Re-signing inside `scripts/notarize.sh`**: notarization and signing
  are separate steps, and the DMG goes through `notarize.sh` too.

## Consequences

- A Sparkle upgrade that moves or adds a helper fails `make check-release`
  (an executable not signed by the team) until `sign-sparkle.sh` names it.
- The re-signing needs the signing identity's key, so it can show the
  keychain's password prompt during a release, as the build itself can.
