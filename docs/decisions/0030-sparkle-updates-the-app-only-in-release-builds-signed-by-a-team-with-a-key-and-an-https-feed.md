# 0030. Sparkle updates the app only in release builds signed by a team, with a key and an https feed

- Status: accepted
- Date: 2026-11-29

## Context

[0024](0024-sparkle-updates-the-app-only-in-release-builds-with-a-key-and-an-https-feed.md)
turned the updater on for every release build with an https feed and a
public key. Since 1.14.0, `project.yml` holds the maintainer's key, so that
covers copies people build themselves too: `make build-release` and
`make install` without a Developer ID make a release build signed ad hoc,
with the same feed and key as the official one.

Such a copy checks the official feed and offers the official release as an
update. The update's EdDSA signature verifies, since the key is the same;
whether Sparkle's code-signature comparison between the old and new app
then lets it install over an ad hoc copy, or stops with an error, was never
tested. Either outcome is wrong for someone who built Markraw from source:
their own build (with their changes, or from their branch) replaced by the
maintainer's, or an update offer that fails.

## Decision

- `UpdateService.Configuration` gains a fourth condition,
  `isSignedByTeam`: the running app's code signature names a team. The
  updater runs only in a release build (`#if DEBUG` off) whose `SUFeedURL`
  is an https URL with a host, whose `SUPublicEDKey` is non-empty, and
  whose signature has a team identifier. Otherwise there's no
  `SPUStandardUpdaterController`, and **Check for Updates…** and the
  Updates section of Settings → General are hidden, as before.
- `Configuration.teamIdentifier(of:)` reads the team identifier from the
  bundle's signature with `SecStaticCodeCreateWithPath` and
  `SecCodeCopySigningInformation` (`kSecCodeInfoTeamIdentifier`). It only
  reads the signature; Gatekeeper and Sparkle validate it. A Developer ID
  signature has a team (checked on the 1.14.0 release); an ad hoc one,
  Xcode's default here (`CODE_SIGN_IDENTITY: "-"`), has none (checked on a
  `make build-release` without `Makefile.local`). It's read only for
  release builds, so Debug runs and the test host skip it.
- Everything else in 0024 stands: Sparkle 2 as a pinned package, automatic
  daily checks, no entitlements, the Combine mirror of
  `canCheckForUpdates`.

## Alternatives

- **A separate build setting for self-built copies** (an empty key unless
  a flag is set): the default would have to be "off" for anyone cloning the
  repo, so the release flow would need to set it, and a forgotten flag
  would ship a release that can't update. The signature is already what
  separates the two kinds of copy.
- **Requiring a Developer ID certificate specifically** (checking the
  certificate chain, not just the team): stricter, but an Apple Development
  certificate also has a team and is just as much the developer's own
  signature. Reading the team is simpler and enough for this question.
- **Leaving it to Sparkle:** its checks are about whether an update is
  genuine, not about whether this copy should take updates at all, so they
  either replace the self-built copy or fail the offer, as above.

## Consequences

- A copy built with `make install` or `make build-release` without
  `SIGN_IDENTITY` has no Check for Updates… item and never contacts the
  feed. People who build Markraw themselves update by building again.
- Release builds signed with the Developer ID behave as before; the 1.14.0
  release has a team, so its update to the next release works.
- `UpdateServiceTests` covers the ad hoc case with a pure `Configuration`,
  and checks that the test host, signed ad hoc, reads as having no team.
- [0024](0024-sparkle-updates-the-app-only-in-release-builds-with-a-key-and-an-https-feed.md)
  is superseded by this record.
