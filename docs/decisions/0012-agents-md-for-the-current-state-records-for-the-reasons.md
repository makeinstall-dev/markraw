# 0012. AGENTS.md for the current state, records for the reasons

- Status: accepted
- Date: 2026-11-11

## Context

`AGENTS.md` (read by Claude Code as `CLAUDE.md`) had grown to over 10k
tokens (61 KB, 7.7k words), sent with every agent request. Much of it was history and
reasoning: why the app is unsandboxed, why previews aren't written to
disk, why the legacy preferences domain wins. Plans for unfinished work
had nowhere to go once done.

## Decision

- `AGENTS.md` describes how the code is now and the rules to follow, and
  links to a decision record for the reasons.
- `docs/decisions/` holds numbered records (Context, Decision,
  Alternatives, Consequences). A record is never edited once accepted; a
  change of mind is a new record that supersedes it. `make decision
  TITLE="…"` creates the next one and adds it to the index.
- A significant change comes with its record, in the same commit.
- `docs/plans/` holds designed but unfinished work. A plan is deleted
  when it's done; its decisions move into records.
- `scripts/check-docs.sh`, run by `make test` (and so by the pre-push
  hook), checks the records' numbering, headings, status and date lines,
  the index, and every plan's Status line and README row.

## Alternatives

- **Keep everything in `AGENTS.md`**: every session pays for the history.
- **Reasons in commit messages only**: hard to find, and nothing says
  which still hold.

## Consequences

- Records 0001–0011 were written after the fact, from the code, the
  commits and the old `AGENTS.md`, so their alternatives are the ones
  that stand out now, not always all that were weighed at the time.
- `AGENTS.md` stays shorter only if new reasons go into records.
