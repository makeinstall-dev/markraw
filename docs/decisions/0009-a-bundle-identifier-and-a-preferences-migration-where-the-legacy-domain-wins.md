# 0009. A bundle identifier, and a preferences migration where the legacy domain wins

- Status: accepted
- Date: 2026-11-10

## Context

Up to 1.9.1, `Markraw/Info.plist` had no `CFBundleIdentifier`,
`CFBundleExecutable`, `CFBundleName` or `CFBundlePackageType`, and with
`GENERATE_INFOPLIST_FILE: false` Xcode added none of them. The bundle had
no identifier: Launch Services, the QuickLook parent relationship and
signing lacked it, and `UserDefaults.standard` was the process-name
domain `Markraw`. Every user's favorites and settings lived there.

## Decision

- `Markraw/Info.plist` has those keys, as build-setting references, so
  `UserDefaults.standard` is the bundle-id domain
  `com.carlosroberto.markraw`.
- `PreferencesMigration.runAtLaunch()`, the first line of
  `MarkrawApp.init` (before any store or `@AppStorage` reads), copies
  **every** key of the persistent `Markraw` domain into `.standard` once,
  then sets `migratedLegacyPreferencesDomain`. It has no list of keys.
- On a conflict the **legacy domain wins**: it's what every shipped build
  used (the bundle-id domain on the maintainer's machine was an empty
  dictionary).
- The legacy domain is left in place, for a rollback to an older build.
- It's skipped in the XCTest host, and takes its domains as parameters so
  tests never touch the real ones.

## Alternatives

- **Migrate a list of known keys**: misses window frames, `AppleLanguages`
  and anything added later.
- **The new domain wins**: the migration runs before anything is read or
  written, so the only values already in the bundle-id domain would be
  stale ones from an older build that briefly had an identifier; letting
  them win would replace the settings every shipped build used.
- **Delete the legacy domain after copying**: an older build would start
  from nothing.

## Consequences

- A migrated `AppleLanguages` is read by Foundation at process start, so a
  language override may apply only from the second launch after the
  upgrade.
- The unit-test host runs as `com.carlosroberto.markraw`, inside the real
  domain: every test-built `AppState` uses throwaway suites
  (`isolatedSettings()`, `isolatedFavorites()`), and no test touches
  `UserDefaults.standard`.
