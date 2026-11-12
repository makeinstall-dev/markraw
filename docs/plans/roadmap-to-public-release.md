# Plan: roadmap to a public release

Markraw 1.10.0 has the features to compete (Mermaid, math, GitHub alerts, session restore), but it isn't public yet: the repo is private, the app isn't signed or notarized, and there's no website. This plan splits the remaining work into tasks that separate agent sessions can run in parallel, in waves ordered by their dependencies.

**Status:** in progress. A, B and C are integrated on `chore/roadmap-integration`; D started on 2026-11-11, E waits for D. Task F has its own branch and stays blocked.

## Tasks

| # | Task | Depends on | Touches |
|---|---|---|---|
| A | Decision records — **done** (integrated) | – | `docs/decisions/`, `AGENTS.md`, Makefile, `scripts/` |
| B | Plans for D, E and going public — **done** (integrated) | A's conventions | `docs/plans/` |
| C | Split the user guide into pages — **done** (integrated) | – | `docs/`, README links |
| D | Screenshot automation — **done** (branch `feat/screenshot-automation`, [0013](../decisions/0013-ui-tests-run-markraw-isolated-under-its-own-bundle-id.md)) | B's screenshots plan | app code, `project.yml`, Makefile |
| E | Website ([plan](website.md)) | C, D, B's website plan | `website/`, Makefile |
| F | Signing, notarization and auto-updates ([plan](signing-and-updates.md)) | A paid Apple Developer account, hosting decision | branch `feat/auto-updates` |

### A. Decision records

Done: [docs/decisions/](../decisions/README.md) (12 records, `make decision`, `scripts/check-docs.sh` run by `make test`) and a trimmed `AGENTS.md` that links to them.

### B. Plans

Done: the screenshot automation plan (D, since finished and deleted), [website.md](website.md) (E) and [going-public.md](going-public.md), each linked from [README.md](README.md). They replace the sketches that were here.

### C. Split the user guide

Done: one page per topic in [docs/guide/](../guide/), with [USER_GUIDE.md](../USER_GUIDE.md) as the index.

### D. Screenshot automation

Done: `make screenshots` regenerates [docs/screenshots/](../screenshots.md) from the app; the decisions are in [0013](../decisions/0013-ui-tests-run-markraw-isolated-under-its-own-bundle-id.md).

### E. Website

See [website.md](website.md).

### F. Signing, notarization and auto-updates

Has its own plan: [signing-and-updates.md](signing-and-updates.md). It's blocked on a paid Apple Developer account and on where updates are hosted; while the repo is private, the release-asset feed isn't reachable by installed copies.

## Waves

1. **A and C in parallel.** A owns `AGENTS.md` and the Makefile for this wave; C only edits docs and leaves notes for A.
2. **After A merges: B, then D** (a code change, so it gets a review).
3. **E**, once C and D are merged.
4. **F** whenever the Apple Developer account exists. [Going public](going-public.md) comes after F.

## Working rules for parallel sessions

- One worktree and one branch per session (`docs/decision-records`, `docs/split-user-guide`, `feat/screenshot-automation`, …), named as in the global conventions.
- One owner per wave for `AGENTS.md` and the Makefile; other sessions leave their notes for the owner.
- Merge in order by rebasing and fast-forwarding; run `make generate` when `project.yml` conflicts.
- Brief sessions by pointing at this plan, its follow-up plans and the decision records, instead of restating them.
- Parallel sessions spend the weekly usage limit faster. Run at most two working sessions plus a reviewer at a time.
