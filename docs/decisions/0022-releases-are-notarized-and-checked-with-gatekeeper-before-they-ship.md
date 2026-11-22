# 0022. Releases are notarized and checked with Gatekeeper before they ship

- Status: accepted
- Date: 2026-11-22

## Context

A release signed with a Developer ID
([0021](0021-releases-are-signed-with-a-developer-id-that-stays-out-of-the-repository.md))
but not notarized is still blocked on first launch: Gatekeeper reports
"Unnotarized Developer ID", and the way past it is the same *Open Anyway*
as for an unsigned app. Apple's notary service scans a signed build and
issues a ticket; with the ticket stapled to the file, Gatekeeper accepts it
on a Mac that is offline too.

A release is two files, a zip and a disk image, and the app inside each
must carry the ticket.

## Decision

- `make dist`, `make dmg`, `make package` and `make prepare` notarize what
  they build when `NOTARY_PROFILE` is set in `Makefile.local`. It names a
  `notarytool` keychain profile, made once with
  `xcrun notarytool store-credentials`; the profile holds an app-specific
  password, which never appears in the repository or on a command line.
- The order is: build → `notarize-app` (submit the Release build, wait,
  staple the ticket to the app in place) → `package-zip` and `package-dmg`
  from the stapled app → sign the disk image, notarize it and staple it.
  `scripts/notarize.sh <app or dmg> <profile>` does the submit, wait and
  staple, and prints Apple's findings when the verdict isn't `Accepted`.
- `make package` is that sequence, built once, with no changelog and no
  commit. `make prepare` runs it between writing `CHANGELOG.md` and
  committing.
- After notarizing, `make package` runs `scripts/check-release.sh` on the
  two files (also `make check-release`). It unpacks the zip and mounts the
  disk image, and fails unless `spctl` says `accepted` with
  `source=Notarized Developer ID` for both apps and the disk image, each
  has its ticket stapled, the signatures are intact, and every executable
  in the app is signed with a Developer ID by one team, with the hardened
  runtime, a secure timestamp and no `get-task-allow` entitlement. It
  launches nothing. A failure stops `make prepare` before its commit.
- The zip is made with `ditto -c -k --sequesterRsrc --keepParent`, and the
  disk image is staged with `ditto`, which keep what a signature covers.
- Without `NOTARY_PROFILE` the notarization and the check are skipped with
  a note, so a fresh clone still builds a release. `NOTARY_PROFILE` without
  `SIGN_IDENTITY` stops the build: the service rejects an ad hoc signature.

## Alternatives

- **Shipping signed but not notarized**, with the *Open Anyway*
  instructions: no better for the user than before.
- **Notarizing only the disk image**: the app in the zip would have no
  stapled ticket, and Gatekeeper would need the network to accept it.
- **Notarizing the zip that ships**: a zip can't be stapled, so the app
  inside it would have no ticket either. The archive sent to Apple is a
  temporary one.
- **Trusting `notarytool`'s `Accepted`** without `spctl`: it says Apple
  accepted the upload, not that the files to be published are the stapled
  ones.
- **A GitHub Actions workflow**: it would need the certificate and the
  password as repository secrets. Releases are made on the maintainer's
  Mac.

## Consequences

- A release needs the network and takes a few minutes longer. Apple's
  service is occasionally slow; nothing local speeds it up.
- A plain `xcodebuild build` adds the `get-task-allow` debugging
  entitlement, and the notary service rejects any executable that has it.
  `CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO` in `SIGN_ARGS` leaves it out;
  debug builds keep it.
- `make install` signs but doesn't notarize: a copy built on the same Mac
  isn't quarantined.
- 1.13.0 and earlier stay unsigned. The user guide keeps the *Open Anyway*
  steps for them.
- The first build made this way (1.13.0's code, not published) was
  accepted by the notary service with no issues, and `spctl -a -vv`
  answered `accepted`, `source=Notarized Developer ID` for the app
  unpacked from the zip, the disk image, and the app inside it.
