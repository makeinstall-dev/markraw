#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Downloads the pinned Mermaid and KaTeX builds from the npm registry, verifies
# each tarball's sha256, and copies only the files Markraw ships into
# Markraw/Resources/vendor/. Run via `make vendor`. To bump a library, change
# its version + sha256 below (cross-check the sha512 against the registry's
# `dist.integrity`) and re-run.
set -euo pipefail

MERMAID_VERSION="11.17.2"
MERMAID_SHA256="6ad2f42c3fc26bbf9e45cbb6d11898972573ea52b33a5f4ff51952899f950ffd"
KATEX_VERSION="0.16.47"
KATEX_SHA256="ad2d1ab2f7fcc227019784320e8a2c5218ff6bb333b36df4136d10365ae29375"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEST="$ROOT/Markraw/Resources/vendor"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

fetch() { # name version sha256 -> extracts into $WORK/<name>
    local name="$1" version="$2" sha="$3"
    local tgz="$WORK/$name-$version.tgz"
    curl -fsSL "https://registry.npmjs.org/$name/-/$name-$version.tgz" -o "$tgz"
    local actual
    actual="$(shasum -a 256 "$tgz" | cut -d' ' -f1)"
    if [[ "$actual" != "$sha" ]]; then
        echo "error: $name-$version.tgz sha256 mismatch" >&2
        echo "  expected $sha" >&2
        echo "  actual   $actual" >&2
        exit 1
    fi
    mkdir -p "$WORK/$name"
    tar -xzf "$tgz" -C "$WORK/$name"
}

fetch mermaid "$MERMAID_VERSION" "$MERMAID_SHA256"
fetch katex "$KATEX_VERSION" "$KATEX_SHA256"

rm -rf "$DEST"
mkdir -p "$DEST/katex/fonts"
cp "$WORK/mermaid/package/dist/mermaid.min.js" "$DEST/"
cp "$WORK/katex/package/dist/katex.min.js" "$WORK/katex/package/dist/katex.min.css" "$DEST/katex/"
# woff2 only: every WebKit Markraw supports reads it, so the woff/ttf
# fallbacks the CSS also lists would just be dead weight.
cp "$WORK/katex/package/dist/fonts/"*.woff2 "$DEST/katex/fonts/"

{
    echo "mermaid $MERMAID_VERSION sha256:$MERMAID_SHA256"
    echo "katex $KATEX_VERSION sha256:$KATEX_SHA256"
} > "$DEST/VERSIONS"

{
    echo "Third-party libraries bundled with Markraw (both MIT-licensed)."
    echo
    echo "=== mermaid $MERMAID_VERSION (https://github.com/mermaid-js/mermaid) ==="
    cat "$WORK/mermaid/package/LICENSE"
    echo
    echo "=== katex $KATEX_VERSION (https://github.com/KaTeX/KaTeX) ==="
    cat "$WORK/katex/package/LICENSE"
} > "$DEST/LICENSES"

echo "Vendored mermaid $MERMAID_VERSION and katex $KATEX_VERSION into ${DEST#"$ROOT"/}"
