# Plan: roadmap to a public release

Markraw 1.10.0 has the features to compete (Mermaid, math, GitHub alerts, session restore), but it isn't public yet: the repo is private, the app isn't signed or notarized, and there's no website. This plan splits the remaining work into tasks ordered by their dependencies.

**Status:** blocked. Tasks A–E are done (2026-11-11). What's left is task F, which needs a paid Apple Developer account and a hosting decision, then [going public](going-public.md), which includes publishing the website.

## Tasks

| # | Task | Depends on | Touches |
|---|---|---|---|
| A | Decision records — **done** (integrated) | – | `docs/decisions/`, `AGENTS.md`, Makefile, `scripts/` |
| B | Plans for D, E and going public — **done** (integrated) | A's conventions | `docs/plans/` |
| C | Split the user guide into pages — **done** (integrated) | – | `docs/`, README links |
| D | Screenshot automation — **done** (integrated, [0013](../decisions/0013-ui-tests-run-markraw-isolated-under-its-own-bundle-id.md)) | B's screenshots plan | app code, `project.yml`, Makefile |
| E | Website — **done** (integrated, [0014](../decisions/0014-the-website-is-built-from-the-repo-s-docs-with-hugo.md); publishing: [going public](going-public.md#website-hosting)) | C, D, B's website plan | `website/`, Makefile |
| F | Signing, notarization and auto-updates ([plan](signing-and-updates.md)) | A paid Apple Developer account, hosting decision | branch `feat/auto-updates` |

### A. Decision records

Done: [docs/decisions/](../decisions/README.md) (records 0001–0012, `make decision`, `scripts/check-docs.sh` run by `make test`) and a trimmed `AGENTS.md` that links to them.

### B. Plans

Done: the screenshot automation plan (D, since finished and deleted), the website plan (E, since finished and folded into going public) and [going-public.md](going-public.md).

### C. Split the user guide

Done: one page per topic in [docs/guide/](../guide/), with [USER_GUIDE.md](../USER_GUIDE.md) as the index.

### D. Screenshot automation

Done: `make screenshots` regenerates [docs/screenshots/](../screenshots.md) from the app; the decisions are in [0013](../decisions/0013-ui-tests-run-markraw-isolated-under-its-own-bundle-id.md).

### E. Website

Done: a Hugo site in `website/`, built from the repo's docs ([0014](../decisions/0014-the-website-is-built-from-the-repo-s-docs-with-hugo.md)). Publishing it waits on hosting: [going public](going-public.md#website-hosting).

### F. Signing, notarization and auto-updates

Has its own plan: [signing-and-updates.md](signing-and-updates.md). It's blocked on a paid Apple Developer account and on where updates are hosted; while the repo is private, the release-asset feed isn't reachable by installed copies.

## Open items from tasks A–E

- **Retina screenshots:** `docs/screenshots/` was taken on a 1× display (1280×800). Re-run `make screenshots` on a Retina display before going public, so the README hero and the website's hero and Open Graph image are sharp.
- **`sample-images-light` lags one run:** `samples/images.md` embeds `welcome-light.png`, and the images shot is taken before the new welcome shot is written, so it shows the previous run's welcome screen. Point the sample at an image under `samples/assets/`, or run `make screenshots` twice after changing the welcome screen.
- **Possible bug, not checked in the app:** clicking a favorite while the active tab has unsaved edits calls `AppState.selectFileWithUnsavedCheck` (`FavoritesPanelView.swift:76`), which sets `showUnsavedAlert`, but no view presents an alert bound to it, so the click likely does nothing. `SidebarView.swift:15` also still mentions the removed navigation history.
- **Missing from the user guide:** Reveal in Finder in a file's right-click menu; Remove for files opened on their own; the "file changed on disk" banner with Reload / Keep My Version; the sidebar updating live while Markraw is in front; search across all files also covering files opened on their own; the Reset buttons on the Settings sliders and the Ignored Folders list.
- **Unverified by hand:** the UI-test refusal under the real bundle id is unit-tested only (nothing was launched under `com.carlosroberto.markraw` on purpose); the website's Mermaid theme doesn't follow a live appearance switch.
