# 0021. Releases are signed with a Developer ID that stays out of the repository

- Status: accepted
- Date: 2026-11-22

## Context

Releases up to 1.13.0 were signed ad hoc. Gatekeeper blocks an ad hoc
signed app the first time a downloaded copy is opened, and since macOS 15
the only ways past it are System Settings → Privacy & Security → Open
Anyway, or removing the quarantine attribute in Terminal. The user guide
had a section for it, and the going-public plan was waiting on it.

The maintainer joined the Apple Developer Program and has a Developer ID
Application certificate in the login keychain. The identity and the team ID
belong to one person and one Mac, and the repository is going public: a
clone must build without them.

Notarization ([0022](0022-releases-are-notarized-and-checked-with-gatekeeper-before-they-ship.md))
requires the hardened runtime, which restricts what a process may do unless
an entitlement allows it. [0002](0002-the-app-is-unsandboxed-quicklook-is-sandboxed-and-offline.md)
asks for a record before either target gets a new entitlement.

## Decision

- Release builds take their signing from the gitignored `Makefile.local`:
  `SIGN_IDENTITY` (the certificate's full name) and `TEAM_ID`.
  `Makefile.local.example` documents them with placeholders. Neither value
  is written into a tracked file.
- When `SIGN_IDENTITY` is set, `make build-release` passes `SIGN_ARGS` to
  `xcodebuild`: `CODE_SIGN_STYLE=Manual`, the identity and team, the
  hardened runtime (`ENABLE_HARDENED_RUNTIME=YES`), a secure timestamp
  (`OTHER_CODE_SIGN_FLAGS=--timestamp`) and
  `CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO`. Settings given on the command
  line apply to every target, so the QuickLook extension is signed the same
  way, with its own entitlements file.
- When it isn't set, a release is signed ad hoc as before, and the build
  says so. `project.yml` keeps `CODE_SIGN_IDENTITY: "-"`.
- Debug builds, the unit tests and the UI tests are always ad hoc.
- **No entitlement is added** to either target for the hardened runtime.
  The app keeps `com.apple.security.app-sandbox` false and nothing else;
  the extension keeps the three it had.

### Why no entitlement is needed

What the app does that the hardened runtime could restrict, and what was
found:

- **The source.** Outside the web views the app runs no JavaScript engine
  of its own, loads no plug-in or library at run time, starts no process,
  and sends no Apple event to another app. The only `NSAppleScript` is in
  `CLIInstaller`. Neither `Info.plist` asks for a protected resource
  (camera, microphone, contacts and so on).
- **`WKWebView`.** JavaScript is compiled in WebKit's own web content
  process, which carries Apple's entitlements, so the host app needs no
  `com.apple.security.cs.allow-jit`. A test program signed with the
  Developer ID and the hardened runtime, with no entitlements, loaded a
  page from a custom URL scheme handler in a `WKWebView`, ran a loop of
  five million iterations and a class static block, and read the result
  back with `evaluateJavaScript`.
- **The command line tool installer.** `do shell script` is a scripting
  addition that runs in the calling process; it sends no Apple event to
  another app, which is what `com.apple.security.automation.apple-events`
  is for. The same test program ran `do shell script "id -u"` and
  `do shell script "id -u" with administrator privileges`: the first
  returned the user's id, the second showed the system's password dialog
  and returned 0.
- **File access.** The hardened runtime doesn't restrict it. The files
  behind macOS's privacy prompts (Desktop, Documents, Downloads) ask as
  they did before, and the prompt names an identity that no longer changes
  with every build.
- **The notary service** accepted both executables with no issue reported.

The signed Markraw itself was not launched for this: only its maintainer
opens a build under the real bundle id
([0013](0013-ui-tests-run-markraw-isolated-under-its-own-bundle-id.md)).
The QuickLook extension under the hardened runtime was checked by signature
and by notarization, not by a preview in Finder.

## Alternatives

- **The identity in `project.yml`**: a clone would fail to build without
  the maintainer's private key, and the team ID would be public.
- **Reading the identity from the keychain in the Makefile** (the first
  "Developer ID Application" found): no setting to write, but a Mac with
  two such certificates would sign with whichever came first, and a
  contributor with their own certificate would sign Markraw's bundle id
  without asking to.
- **A `TEAM_ID` make variable alone, with `CODE_SIGN_IDENTITY="Developer ID Application"`**:
  what the `feat/auto-updates` branch had. It works, but the release would
  then depend on Xcode's matching of a partial name.
- **`xcodebuild archive` and `-exportArchive`**: the route Xcode's
  Organizer takes. It needs an export options file and a second build path
  beside `scripts/build.sh`.
- **Entitlements added as a precaution** (`allow-jit`, Apple events,
  `disable-library-validation`): each one widens what a compromised
  process could do, and none is needed.

## Consequences

- The first signed build on a Mac asks to use the key. *Always Allow*
  stops it asking again.
- A signing attempt that is interrupted can leave a `.cstemp` file in the
  built app, after which signing fails with "invalid or unsupported format
  for signature". `make clean` clears it.
- `make install` installs a signed copy when the identity is set, so
  macOS's privacy grants for it survive a reinstall.
- Anything embedded in the app later (a framework, a helper) has to be
  signed by the same team with the hardened runtime.
  `scripts/check-release.sh` fails a release in which an executable isn't.
- A change that makes the app load code, send Apple events to another app
  or use a protected resource needs its entitlement, and a record.
- The team ID is embedded in every signed app, so it isn't a secret. It
  still stays out of tracked files: before a push,
  `git grep -n "$TEAM_ID"` (with the value from `Makefile.local`) should
  print nothing.
