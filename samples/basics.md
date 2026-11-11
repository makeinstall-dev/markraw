# Basics

The everyday building blocks of GitHub-flavored Markdown.

## Headings

# Heading level 1
## Heading level 2
### Heading level 3
#### Heading level 4
##### Heading level 5
###### Heading level 6

Setext heading level 1
======================

Setext heading level 2
----------------------

## Text formatting

Plain text with **bold**, *italic*, ***bold and italic***, ~~strikethrough~~ and `inline code`.

Underscores work too: __bold__ and _italic_.

HTML tags fill the gaps: <kbd>⌘</kbd> <kbd>S</kbd> for keys, H<sub>2</sub>O for subscript, x<sup>2</sup> for superscript, <mark>highlighted text</mark>, and <ins>underlined text</ins>.

A line ending with two spaces  
continues on the next line without starting a new paragraph. So does a backslash\
at the end of a line.

Characters with a special meaning can be escaped: \*not italic\*, \# not a heading, \`not code\`.

## Links

- Inline link: [GitHub](https://github.com)
- Link with a title: [Markdown guide](https://www.markdownguide.org "Hover to see this title")
- Bare URL, linked automatically: https://github.com
- Email, linked automatically: <hello@example.com>
- Reference-style link: [CommonMark][commonmark]
- Link to another file in this folder: [Tables](tables.md)
- Link to a section of this page: [jump to Images](#images)

[commonmark]: https://commonmark.org

## Lists

Unordered list:

- First item
- Second item
  - Nested item
  - Another nested item
    - A third level
- Third item

Ordered list:

1. First step
2. Second step
   1. A sub-step
   2. Another sub-step
3. Third step

An ordered list can start at any number:

7. Seventh
8. Eighth

A list item can hold more than one paragraph:

- The first paragraph of an item.

  A second paragraph in the same item, indented to line up with the text.

## Task lists

- [x] Write the first draft
- [x] Add examples
- [ ] Review the wording
- [ ] Publish

## Blockquotes

> A blockquote can hold **formatting**, `code` and [links](https://github.com).
>
> It can also span several paragraphs.

> Blockquotes can be nested.
>
> > This is a quote inside a quote.

## Horizontal rules

Three or more dashes, asterisks or underscores make a rule:

---

***

___

## Images

![A landscape with mountains and a sun](assets/landscape.svg)

Formats, sizing, alignment and paths are covered in [Images](images.md).

## Inline HTML

<details>
<summary>Click to expand</summary>

Hidden content, shown when the summary is clicked. It can hold **Markdown** too.

</details>

<p align="center">A centered paragraph, written in HTML.</p>
