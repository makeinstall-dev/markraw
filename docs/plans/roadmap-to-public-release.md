# Plan: roadmap to a public release

Markraw 1.10.0 has the features to compete (Mermaid, math, GitHub alerts, session restore), but it isn't public yet: the repo is private, the app isn't signed or notarized, and there's no website. This plan splits the remaining work into tasks that separate agent sessions can run in parallel, in waves ordered by their dependencies.

**Status:** proposed. Nothing started yet, except task F, which has a branch.

## Tasks

| # | Task | Depends on | Touches |
|---|---|---|---|
| A | Decision records | – | `docs/decisions/`, `AGENTS.md`, Makefile, `scripts/` |
| B | Plans for D, E, F and going public | A's conventions | `docs/plans/` |
| C | Split the user guide into pages | – | `docs/`, README links |
| D | Screenshot automation | B's screenshots plan | app code, `project.yml`, Makefile |
| E | Website | C, D, B's website plan | `website/`, Makefile |
| F | Signing, notarization and auto-updates | A paid Apple Developer account | branch `feat/auto-updates` |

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

Write a plan for each of D, E and F, plus one for **going public**: repo visibility, the repo's About and topics, a Homebrew cask, the landing page, and upgrade notes for the first public release (macOS 13.3 minimum, larger app, set "Always Open With" again, `qlmanage -r`). Each plan replaces the sketch below and is linked from the table in [README.md](README.md).

### C. Split the user guide

`docs/USER_GUIDE.md` is one file of about 470 lines; a docs site wants one page per topic. Split it into `docs/guide/*.md`: installation, workspace and windows, editing, search, rendering (diagrams, math, alerts, front matter), export, QuickLook, command line, settings, troubleshooting. `USER_GUIDE.md` becomes a short index that links to the pages, so it still reads well on GitHub. Keep the anchors other docs link to working, or update those links.

### D. Screenshot automation

`make screenshots` regenerates `docs/screenshots/` from the running app. The approach was chosen over a `screencapture` shell script (fragile, needs Screen Recording for the terminal) and fastlane (adds Ruby for App Store features Markraw doesn't use):

1. **Screenshot mode in the app:** under an environment variable, use a throwaway UserDefaults suite, don't save the session, skip the preferences migration. Launch arguments set the scene (folder, file, view mode, app and Markdown theme, window size, `-AppleLanguages (en)`); macOS reads the argument domain without persisting it. This also closes the XCUITest caveat noted in `AGENTS.md` under Session restore.
2. **A UI test target**, e.g. `MarkrawScreenshots`, one test per shot, each waiting for the preview's `body[data-render-state="done"]` before `app.windows.firstMatch.screenshot()`.
3. **`make screenshots`:** run the target, export the attachments with `xcrun xcresulttool export attachments`, optimize them with `sips`, copy them into `docs/screenshots/`.

Do it in two steps: first one shot (the preview of `samples/basics.md`, light) to prove the permission prompts (Accessibility, possibly Screen Recording, approved once) and the export; then the full set (preview, edit, split, table of contents, diagrams, math, alerts, Settings, dark variants), and update `docs/screenshots.md` and the README. Shots use the documents in `samples/`.

### E. Website

Same stack as the tux site (`~/projects/personal/tux/website`): Hugo, with CSS from Tailwind's standalone CLI, in `website/`, built by `make website` and served by `make website-serve`.

- **Built from the repo, nothing copied:** Hugo module mounts for `docs/guide/`, `CHANGELOG.md`, `samples/` and `docs/screenshots/`; a `data/docs.toml` that maps files to pages; contributor docs (`AGENTS.md`, `CONTRIBUTING.md`) stay out.
- **Render hooks:** links (repo-relative `.md` → site URLs), headings (GitHub-style anchors), Mermaid code blocks, math (Hugo's passthrough extension plus KaTeX) and GitHub alerts (blockquote hook).
- **Pages:** home, docs, a rendering gallery (each sample next to a screenshot of Markraw rendering it), keyboard shortcuts, changelog, download.
- **Positioning:** "a native Markdown workspace for your repos and docs folders". Home sections: several folders per window and session restore; finding anything (⌘P, search inside every file, accent-insensitive); renders like GitHub (Mermaid, math, alerts, front matter, offline); read, edit or split, with live reload; private by design (no telemetry, offline QuickLook, nothing written into your folders); runs on macOS 13.3+; self-contained HTML and PDF export; the `markraw` command; 15 languages. Don't name or copy competitors.
- **Hosting:** the repo is private. GitHub Pages from a private repo needs a paid plan, so use Cloudflare Pages or Netlify, or wait until the repo is public.

### F. Signing, notarization and auto-updates

Continue `feat/auto-updates`: rebased onto main, Sparkle 2.10.1, an https-feed and signing-key gate (`UpdateService.Configuration`), feed published as a release asset, `scripts/notarize.sh`. Without a Developer ID everything builds and the updater stays off. Shipping updates needs a paid Apple Developer account (Developer ID certificate, notarization). Open UX point: the Settings caption says Markraw checks once a day, but automatic checks start off (`SUEnableAutomaticChecks` is unset); set it or reword the caption.

## Waves

1. **A and C in parallel.** A owns `AGENTS.md` and the Makefile for this wave; C only edits docs and leaves notes for A.
2. **After A merges: B, then D** (a code change, so it gets a review).
3. **E**, once C and D are merged.
4. **F** whenever the Apple Developer account exists. Going public comes after F.

## Working rules for parallel sessions

- One worktree and one branch per session (`docs/decision-records`, `docs/split-user-guide`, `feat/screenshot-automation`, …), named as in the global conventions.
- One owner per wave for `AGENTS.md` and the Makefile; other sessions leave their notes for the owner.
- Merge in order by rebasing and fast-forwarding; run `make generate` when `project.yml` conflicts.
- Brief sessions by pointing at this plan, its follow-up plans and the decision records, instead of restating them.
- Parallel sessions spend the weekly usage limit faster. Run at most two working sessions plus a reviewer at a time.
