# 0027. The update-signing key is EdDSA, kept in the keychain and backed up outside the repository

- Status: accepted
- Date: 2026-11-25

## Context

Sparkle installs an update only when the archive's EdDSA (ed25519)
signature verifies against `SUPublicEDKey` in the installed copy
([0024](0024-sparkle-updates-the-app-only-in-release-builds-with-a-key-and-an-https-feed.md)).
Whoever holds the private key can sign an update every installed copy
accepts; whoever loses it can't sign one at all. Sparkle's
`generate_keys` creates the pair and stores the private half in the login
keychain ([Documentation](https://sparkle-project.org/documentation/),
"EdDSA (ed25519) signatures"), and warns that it is erased with the
keychain.

## Decision

- The key is made once with `make sparkle-keys` (Sparkle's
  `generate_keys`, from the Swift package's artifact in this checkout's
  DerivedData). The private half stays in the maintainer's login keychain;
  the public half goes in `project.yml` as `SPARKLE_PUBLIC_ED_KEY`.
- `make sparkle-export-key` (`generate_keys -x`) writes the private key to
  `./sparkle_private_key`, which `.gitignore` excludes, to be stored in a
  password manager and deleted. `generate_keys -f` imports it on another
  Mac.
- The key never appears in a tracked file, a command line or the Makefile.
  `scripts/appcast.sh` signs with `sign_update`, which reads the keychain,
  and refuses to sign when the keychain's public key (`generate_keys -p`)
  differs from `SPARKLE_PUBLIC_ED_KEY`, since installed copies would
  reject that update.

## Alternatives

- **Only Apple's code signature, no EdDSA key**: Sparkle's documentation
  makes the EdDSA signature the baseline for every update, and with both a
  stolen Developer ID certificate isn't enough to push one.
- **The private key as a file in the repository or a CI secret**: anyone
  with read access could sign updates. Releases are made on the
  maintainer's Mac
  ([0022](0022-releases-are-notarized-and-checked-with-gatekeeper-before-they-ship.md)).
- **No backup**: erasing the Mac would leave installed copies with no
  update they accept, short of Sparkle's key rotation.

## Consequences

- Only the maintainer's Mac, or one the backup was imported into, can make
  a release with the updater on.
- If the private key is lost, Sparkle allows rotating it with a release
  signed by the same Developer ID that changes the EdDSA key, but not both
  at once; a lost key and a new certificate together strand every
  installed copy.
