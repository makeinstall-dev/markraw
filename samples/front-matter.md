---
title: Front matter
author: Ada Lovelace
date: 2026-11-11
draft: false
tags: [markdown, metadata, yaml]
categories:
  - documentation
  - examples
summary: >
  A folded block of text that wraps
  onto a single line.
notes: |
  A literal block keeps
  its line breaks.
---

# Front matter

The YAML block at the very top of this file, between the two `---` lines, is shown as a table above this heading instead of as raw text.

It supports:

- simple `key: value` pairs (`title`, `author`, `date`, `draft`)
- inline lists, like `tags: [markdown, metadata, yaml]`
- block lists, with one `- item` per line (`categories`)
- folded (`>`) and literal (`|`) blocks of text (`summary`, `notes`)

Front matter is common in static site generators such as Jekyll, Hugo and Astro, and in note-taking apps.
