# 0011. Plural strings with extra arguments use positional specifiers

- Status: accepted
- Date: 2026-11-10

## Context

UI strings live in the String Catalog `Markraw/Localizable.xcstrings`,
in 15 languages, with plural variations for counts. When a value combines
a plural substitution (`%#@arg1@`) with other arguments, the substitution
consumes argument 1, so a bare `%@` after it reads argument 1 again and
crashes at runtime. `xcrun xcstringstool compile` doesn't catch it.

## Decision

In a value that has a plural substitution, every plain (non-substitution)
argument, such as `%@` or `%lld`, is referenced positionally:
`%#@arg1@: %2$@`, never `%#@arg1@: %@`. Several `%#@argN@` substitutions
in one value need no change.
Every such string gets a test that formats it in every `.lproj`, as
`UnsavedChangesAlertTests` does for the unsaved-changes alert.

## Alternatives

- **Rely on the catalog compiler**: it accepts the broken form.
- **Avoid mixing plurals with other arguments**: forces awkward wording in
  languages whose plural forms affect the rest of the sentence.

## Consequences

- Translators and agents adding strings follow the positional form; the
  per-language formatting test fails if one doesn't.
