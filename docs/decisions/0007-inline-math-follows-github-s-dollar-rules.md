# 0007. Inline math follows GitHub's dollar rules

- Status: accepted
- Date: 2026-11-10

## Context

`$` is both the TeX inline delimiter and a currency sign. A naive rule
turns "costs $5 and $10" into math. Markraw renders the same documents
people read on GitHub, so it should agree with GitHub on what is math.

## Decision

`markraw-render.js` follows GitHub's syntax:

- Inline: `$…$` and `` $`…`$ `` (backticks, so the TeX may contain `$`);
  `$$…$$` mid-line renders in display style inside the paragraph.
- `$…$`: the opening `$` can't be followed by whitespace; the closing `$`
  can't be preceded by whitespace nor followed by a digit; `\$` is a
  literal dollar. So "costs $5 and $10" stays text.
- Blocks: `$$ … $$` starting and ending lines, and ` ```math ` fences.
  A `$$` block can't span a blank line, so a stray `$$` can't swallow the
  rest of the document.
- `TOCItem.mathBlockEnd` mirrors the block rule, so a heading-like line
  inside math doesn't enter the table of contents.
- `StandaloneLibraries`' Swift-side detection is a superset of these rules
  (it may inline KaTeX that isn't used, never miss it).

## Alternatives

- **Pandoc's or MathJax's defaults**: differ from GitHub in edge cases, so
  documents would render differently in Markraw than on GitHub.
- **Only `$$` and fences**: misses the inline math GitHub renders.

## Consequences

- Two implementations must agree: the JS tokenizer and the Swift TOC and
  export detection. `MermaidMathRenderTests` holds a table of GitHub's `$`
  cases.
