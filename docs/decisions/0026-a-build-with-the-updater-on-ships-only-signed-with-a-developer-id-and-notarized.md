# 0026. A build with the updater on ships only signed with a Developer ID and notarized

- Status: accepted
- Date: 2026-11-25

## Context

Release builds are signed with a Developer ID and notarized when
`SIGN_IDENTITY`, `TEAM_ID` and `NOTARY_PROFILE` are set in `Makefile.local`
([0021](0021-releases-are-signed-with-a-developer-id-that-stays-out-of-the-repository.md),
[0022](0022-releases-are-notarized-and-checked-with-gatekeeper-before-they-ship.md)),
and signed ad hoc otherwise, so a fresh clone still builds a release.

The updater turns on in every release build once `SPARKLE_PUBLIC_ED_KEY`
is set in `project.yml`
([0024](0024-sparkle-updates-the-app-only-in-release-builds-with-a-key-and-an-https-feed.md)).
Sparkle checks an update's code signature against the installed copy's
as well as its EdDSA signature. A published copy signed ad hoc would run
the updater but couldn't move to a Developer ID update on its own; one
that isn't notarized is blocked by Gatekeeper on first launch, and so is
anything it installs.

## Decision

- `check-update-signing`, the first prerequisite of `make dist`,
  `make dmg`, `make package` and `make prepare`, stops them before
  building when `SPARKLE_PUBLIC_ED_KEY` is set and `SIGN_IDENTITY` or
  `NOTARY_PROFILE` is not, naming `Makefile.local.example`.
- `make install` and `make build-release` don't check: they make a copy
  for this Mac, not a file to publish.

## Alternatives

- **Checking only `SIGN_IDENTITY`**: a signed but unnotarized release is
  blocked on first launch, with or without an updater.
- **Turning the updater off in ad hoc builds** (a check of the signature
  at run time): contributors' release builds would behave differently from
  the published ones in a way that tests can't see, and a published ad hoc
  build would still be a mistake.
- **Checking in `make release`**: it runs after the build, the commit and
  the files are made.

## Consequences

- Once the key is in `project.yml`, a contributor without the maintainer's
  certificate can't run `make dist`, `make dmg`, `make package` or
  `make prepare`; `make build-release` and `make install` still work.
- Every published copy that can update itself is signed by the same team,
  so its updates can be checked against it.
