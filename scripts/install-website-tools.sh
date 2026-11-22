#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Installs Hugo and Tailwind's standalone CLI on a Linux x86-64 build
# machine, for .github/workflows/website.yml. Each download is checked
# against the sha256 the workflow pins; a mismatch stops the build. On a
# Mac, install the tools as website/README.md says instead.
#
# Usage: HUGO_VERSION=… HUGO_SHA256=… TAILWIND_VERSION=… TAILWIND_SHA256=… \
#          scripts/install-website-tools.sh <folder>
#
# The tools go in <folder>, which is added to PATH for the workflow's next
# steps (through $GITHUB_PATH, when set).

set -euo pipefail

dir=${1:?usage: scripts/install-website-tools.sh <folder>}
: "${HUGO_VERSION:?}" "${HUGO_SHA256:?}" "${TAILWIND_VERSION:?}" "${TAILWIND_SHA256:?}"

if [ "$(uname -s)-$(uname -m)" != Linux-x86_64 ]; then
    echo "install-website-tools: for Linux x86-64 only (this is $(uname -s) $(uname -m)); see website/README.md" >&2
    exit 1
fi

mkdir -p "$dir"
dir=$(cd "$dir" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# fetch <url> <sha256> <file>: download, then stop unless the hash matches.
fetch() {
    curl --fail --silent --show-error --location --retry 3 --output "$3" "$1"
    echo "$2  $3" | sha256sum --check --quiet -
}

hugo_archive=hugo_extended_${HUGO_VERSION}_linux-amd64.tar.gz
fetch "https://github.com/gohugoio/hugo/releases/download/v${HUGO_VERSION}/${hugo_archive}" \
    "$HUGO_SHA256" "$tmp/$hugo_archive"
tar -xzf "$tmp/$hugo_archive" -C "$tmp" hugo
install -m 755 "$tmp/hugo" "$dir/hugo"

fetch "https://github.com/tailwindlabs/tailwindcss/releases/download/v${TAILWIND_VERSION}/tailwindcss-linux-x64" \
    "$TAILWIND_SHA256" "$tmp/tailwindcss"
install -m 755 "$tmp/tailwindcss" "$dir/tailwindcss"

if [ -n "${GITHUB_PATH:-}" ]; then
    echo "$dir" >> "$GITHUB_PATH"
fi

"$dir/hugo" version
"$dir/tailwindcss" --help | sed -n '/tailwindcss v/p'
