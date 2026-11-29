# 0024. Sparkle updates the app, only in release builds with a key and an https feed

- Status: superseded by [0030](0030-sparkle-updates-the-app-only-in-release-builds-signed-by-a-team-with-a-key-and-an-https-feed.md)
- Date: 2026-11-25

## Context

Markraw had no way to update itself: users found new versions on the
releases page or through Homebrew and replaced the app by hand. Sparkle is
the standard updater for Mac apps distributed outside the App Store. It
reads a feed (an RSS file called the appcast), downloads the update,
checks its EdDSA signature against a public key in the installed app's
`Info.plist`, and replaces and relaunches the app.

A copy without a key, or with a feed it can't trust, shouldn't run an
updater at all: Sparkle shows an alert at launch when its configuration is
incomplete. Debug builds, the test host and the screenshot builds must
never check for updates.

## Decision

- **Sparkle 2** is a Swift package dependency of the app target, pinned to
  an exact version in `project.yml` (2.10.1).
- `UpdateService` wraps `SPUStandardUpdaterController` for SwiftUI. It is
  created only when the pure `UpdateService.Configuration` allows it: a
  release build (`#if DEBUG` off) whose `SUFeedURL` is an `https` URL with
  a host and whose `SUPublicEDKey` is non-empty, both trimmed. Otherwise
  no controller exists, and the **Check for Updates…** menu item and the
  **Updates** section of Settings → General are hidden.
- The key comes from the `SPARKLE_PUBLIC_ED_KEY` build setting, empty in
  the repository until the maintainer creates the key, so merging the
  updater changes no build.
- `SUEnableAutomaticChecks` is `YES` in `Info.plist`: Markraw checks once a
  day (Sparkle's default `SUScheduledCheckInterval`, 86400 seconds) without
  first asking for permission, and asks before installing what it finds
  (`SUAutomaticallyUpdate` is left at its default, off). The toggle in
  Settings overrides it per user.
- `canCheckForUpdates` is mirrored with
  `publisher(for: \.canCheckForUpdates).receive(on: DispatchQueue.main)`,
  not a KVO `observe` closure, which is `@Sendable` and would touch the
  main-actor service from outside it.
- **No entitlements** are added for Sparkle. The app is unsandboxed
  ([0002](0002-the-app-is-unsandboxed-quicklook-is-sandboxed-and-offline.md)),
  and every entitlement Sparkle's documentation describes (the mach-lookup
  temporary exception, `com.apple.security.network.client`, the XPC
  services' settings) is for sandboxed apps: "Applications that are not
  sandboxed should not customize any of these settings"
  ([Customization](https://sparkle-project.org/documentation/customization/),
  Sandboxing Settings; [Sandboxing](https://sparkle-project.org/documentation/sandboxing/)).
  The hardened runtime limits code injection, JIT and debugging, not the
  network, so the release signature
  ([0021](0021-releases-are-signed-with-a-developer-id-that-stays-out-of-the-repository.md))
  needs no exception for Sparkle either. Sparkle 2.10.1's helpers as
  embedded carry no entitlement but `com.apple.application-identifier` on
  `Autoupdate` (checked with `codesign -d --entitlements -`).

## Alternatives

- **Sparkle's default for automatic checks** (key absent): checks start
  off and Sparkle asks for permission on the second launch. It's one more
  dialog for a choice the Settings toggle already offers, and the caption
  there says Markraw checks once a day.
- **Installing updates without asking** (`SUAutomaticallyUpdate`): an app
  that edits files shouldn't relaunch on its own schedule.
- **Updates through Homebrew only**: covers only users who installed with
  Homebrew.
- **An updater of Markraw's own**: download, signature checks and
  replacing a running app are what Sparkle already does and has had
  reviewed.

## Consequences

- Only versions that include Sparkle update themselves. Everyone on an
  earlier version installs the first one by hand, once.
- A Homebrew cask for Markraw needs `auto_updates true`, so Homebrew
  doesn't fight Sparkle.
- The app grows by Sparkle's framework and its helpers, which must be
  signed for notarization
  ([0028](0028-sparkle-s-helpers-are-re-signed-inside-out-with-the-developer-id-before-notarization.md)).
- `UpdateServiceTests` covers the gate: a debug build, a missing or empty
  key, a missing or non-https feed, and the test host all leave the
  updater off.
