# 0025. The update feed is an asset of the latest GitHub release

- Status: accepted
- Date: 2026-11-25

## Context

Sparkle reads one URL, `SUFeedURL`, baked into each installed copy
([0024](0024-sparkle-updates-the-app-only-in-release-builds-with-a-key-and-an-https-feed.md)).
The feed it finds there names the newest version and the zip to download.
An installed copy keeps that URL for as long as it's installed, so it has
to stay valid across repository moves and must never point at an update
whose zip doesn't exist yet.

## Decision

- `SPARKLE_FEED_URL` is
  `https://github.com/makeinstall-dev/markraw/releases/latest/download/appcast.xml`:
  the `appcast.xml` asset of whichever release GitHub marks as latest
  ([0023](0023-the-repo-the-tap-and-the-website-live-under-the-makeinstall-dev-organization.md)).
- `appcast.xml` is not tracked. With `SPARKLE_PUBLIC_ED_KEY` set,
  `make prepare` writes it (`make appcast`, `scripts/appcast.sh`) after
  `make package` has built, notarized and checked the zip, so the
  signature in it is the one of the zip that ships. It lists one item:
  `sparkle:version` is `CURRENT_PROJECT_VERSION` (Sparkle compares build
  numbers), the minimum macOS is read from `project.yml`, the release
  notes are the version's `CHANGELOG.md` section as HTML, and the
  enclosure is `releases/download/v<version>/Markraw-<version>.zip`.
- `make release` refuses to run with the key set unless `appcast.xml`
  names the current version, then passes it to `gh release create` after
  the zip and the DMG. With assets, `gh` creates the release as a draft,
  uploads each one and publishes it last, so the feed can't announce a
  release whose files are still uploading. `make undo-release` deletes the
  release with its assets, so "latest" goes back to the previous release
  and its feed.

## Alternatives

- **A feed committed to the repository**, served from `main` (raw GitHub
  or the website): pushing `main` would announce an update before the
  release and its zip exist, and every release would need a second commit.
- **A feed listing every version**: Sparkle needs only the newest item for
  a full update, and older zips stay on their own release pages.
- **Hosting the feed and zips elsewhere** (a releases-only repository,
  object storage): needed only while the repository is private, since a
  private repository's release assets need a GitHub login. It would change
  `SPARKLE_FEED_URL` and the upload step.

## Consequences

- An update appears to installed copies when its release is published,
  not before. A draft or a pre-release isn't latest, so it announces
  nothing.
- While the repository is private, installed copies can't download the
  feed or the zip. Updates work once the repository is public, or once the
  feed moves to public hosting.
- A release made without the key (any release before the key exists) has
  no `appcast.xml`; while it is latest, a check finds no feed and Sparkle
  reports an error only when the user checks by hand.
