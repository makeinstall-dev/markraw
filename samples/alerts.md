# Alerts

GitHub alerts are blockquotes whose first line is a marker such as `[!NOTE]`.

> [!NOTE]
> Useful information that readers should know, even when skimming.

> [!TIP]
> Helpful advice for doing things better or more easily.

> [!IMPORTANT]
> Key information readers need to achieve their goal.

> [!WARNING]
> Urgent information that needs immediate attention to avoid problems.

> [!CAUTION]
> Advice about risks or negative outcomes of certain actions.

## Rich content inside an alert

> [!TIP]
> Alerts can hold **formatting**, `inline code` and [links](https://github.com).
>
> They can also hold lists:
>
> 1. Open the file
> 2. Press <kbd>⌘</kbd> <kbd>E</kbd>
> 3. Edit and save
>
> And code blocks:
>
> ```bash
> markraw README.md
> ```

## How to write one

```markdown
> [!WARNING]
> The marker goes alone on the first line of the quote.
```

A regular blockquote, for comparison:

> Just a quote, without a marker.
