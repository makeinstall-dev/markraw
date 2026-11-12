# 0002. The app is unsandboxed; QuickLook is sandboxed and offline

- Status: accepted
- Date: 2026-08-05

## Context

Markraw's core workflow is opening arbitrary folders, scanning them and
following changes with FSEvents across their whole tree. Under the App
Sandbox, every folder would need a security-scoped bookmark and the user's
consent again after a relaunch. QuickLook extensions, on the other hand,
must be sandboxed, and a spacebar preview of an untrusted `.md` is a
context where users expect nothing to happen: no network, no tracking
pixels that leak their IP address.

## Decision

- The main app is **unsandboxed**: `Markraw/Markraw.entitlements` sets
  `com.apple.security.app-sandbox` to false. Markraw is a direct-download
  developer tool, not an App Store app.
- The QuickLook extension is **sandboxed**, with read-only access to the
  previewed file (`com.apple.security.files.user-selected.read-only`).
- The QuickLook preview is **offline**. Its page CSP allows images and
  fonts only from `file:` and `data:` and sets `connect-src 'none'`.
- The extension still has `com.apple.security.network.client`, only
  because a sandboxed `WKWebView` can't launch its web content process
  without it. Offline-ness is enforced by the CSP, not by the entitlement.
- Neither target gets a new entitlement without updating this reasoning
  (in a new record).

## Alternatives

- **Sandbox the app**: bookmark ceremony for every folder, consent again
  after relaunch, and FSEvents across user-chosen trees made awkward, for
  a tool distributed outside the App Store.
- **Drop `network.client` from QuickLook**: removed in v1.8.0 (and still
  absent in v1.8.1); every preview rendered blank, so it was restored in
  v1.8.2.
- **Allow remote images in QuickLook, as the app does**: a tracking-pixel
  vector in a preview users expect to be passive.

## Consequences

- Markraw can't go on the Mac App Store as it is.
- The app's own safety rests on what it renders: the preview CSP
  ([0006](0006-csp-inline-scripts-and-the-assets-host-never-unsafe-eval.md))
  and the readable root
  ([0004](0004-the-readable-root-is-limited-to-the-folders-the-user-opened.md)).
- QuickLook previews never show remote images; the app does (`https:`
  only, never plain `http:`).
