# Plan: roadmap to a public release

Markraw 1.10.0 has the features to compete (Mermaid, math, GitHub alerts, session restore), but it isn't public yet: the repo is private, the app isn't signed or notarized, and there's no website. This plan splits the remaining work into tasks that separate agent sessions can run in parallel, in waves ordered by their dependencies.

**Status:** in progress. Wave 1 (A, C) is integrated; wave 2 (B, then D) started on 2026-11-11, integrated on `chore/roadmap-integration`; task F has its own branch and stays blocked.

## Tasks

| # | Task | Depends on | Touches |
|---|---|---|---|
| A | Decision records — **done** (integrated) | – | `docs/decisions/`, `AGENTS.md`, Makefile, `scripts/` |
| B | Plans for D, E and going public | A's conventions | `docs/plans/` |
| C | Split the user guide into pages — **done** (integrated) | – | `docs/`, README links |
| D | Screenshot automation ([plan](screenshot-automation.md)) | B's screenshots plan | app code, `project.yml`, Makefile |
| E | Website ([plan](website.md)) | C, D, B's website plan | `website/`, Makefile |
| F | Signing, notarization and auto-updates ([plan](signing-and-updates.md)) | A paid Apple Developer account, hosting decision | branch `feat/auto-updates` |

### A. Decision records

Adopt the pattern from the tux project (`~/projects/personal/tux/docs/decisions/`), but lighter:

- `docs/decisions/` with a README (what a record is, the template, the index), numbered records with Status, Date, Context, Decision, Alternatives and Consequences. A record is never edited once accepted; a change of mind is a new record with `supersedes NNNN`.
- `make decision TITLE="…"` creates the next record from the template.
- `scripts/check-docs.sh`, run by `make test` or the pre-push hook: record numbering, status lines, the index, and that every plan here has a Status.
- About 12 retroactive records for the decisions that shape the code. Candidates:
  - the app is unsandboxed; QuickLook is sandboxed and offline
  - previews are served from memory through `markraw-preview:`, never written to disk
  - the readable root is limited to the folders the user opened
  - CSP: inline scripts plus `markraw-preview://assets` only, never `unsafe-eval`
  - Mermaid and KaTeX are vendored and lazy-loaded
  - inline math follows GitHub's `$` rules
  - macOS 13.3 is the minimum (Mermaid's ES2022 class static blocks)
  - one `AppState` per window; only favorites are shared
  - session restore: on by default, no unsaved edits, a separate restore window group
  - bundle identifier and preferences migration, where the legacy domain wins
  - plural strings with extra arguments use positional specifiers
- Trim `AGENTS.md` (`CLAUDE.md` links to it) to describe the current state, linking to records for the reasons. It's about 11k tokens and sent with every agent request, so this makes every later session cheaper. Add the rules: a significant change comes with a record in the same commit, and finished plans are deleted.

### B. Plans

Done: [screenshot-automation.md](screenshot-automation.md) (D), [website.md](website.md) (E) and [going-public.md](going-public.md), each linked from [README.md](README.md). They replace the sketches that were here.

### C. Split the user guide

`docs/USER_GUIDE.md` is one file of about 470 lines; a docs site wants one page per topic. Split it into `docs/guide/*.md`: installation, workspace and windows, editing, search, rendering (diagrams, math, alerts, front matter), export, QuickLook, command line, settings, troubleshooting. `USER_GUIDE.md` becomes a short index that links to the pages, so it still reads well on GitHub. Keep the anchors other docs link to working, or update those links.

### D. Screenshot automation

See [screenshot-automation.md](screenshot-automation.md).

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
