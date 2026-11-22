#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Writes build/social-preview.png: the image to upload as the GitHub repo's
# social preview (Settings > General > Social preview), the card shown when
# someone shares a link to the repo. It's the website's own link-preview
# image (og:image, made by website/layouts/_partials/func/og-image.html), so
# both cards look the same: builds the website into website/public, finds
# that image through the home page's og:image tag and copies it. Run by
# `make social-preview`.

set -euo pipefail

cd "$(dirname "$0")/.."

out=build/social-preview.png

scripts/website.sh build

# <meta property="og:image" content="http://…/screenshots/…png"> (minified:
# the attribute may be unquoted), reduced to its path inside the site.
url=$(grep -o 'og:image"* content="*[^" >]*' website/public/index.html | head -1 | sed 's/.*content="*//')
path=${url#*://}
path=/${path#*/}
src=website/public$path
if [ -z "$url" ] || [ ! -f "$src" ]; then
    echo "social-preview: no og:image in website/public/index.html, or its file is missing (${url:-none})" >&2
    exit 1
fi

mkdir -p build
cp "$src" "$out"

width=$(sips -g pixelWidth "$out" | awk '/pixelWidth/ { print $2 }')
height=$(sips -g pixelHeight "$out" | awk '/pixelHeight/ { print $2 }')
bytes=$(stat -f %z "$out")
# GitHub takes PNG, JPG or GIF under 1 MB; 1280x640 is its recommended size,
# and 1200x630 (the website's) has nearly the same shape.
if [ "$bytes" -ge 1000000 ]; then
    echo "social-preview: $out is $bytes bytes; GitHub needs under 1 MB" >&2
    exit 1
fi
echo "✓ $out (${width}x${height}, $((bytes / 1024)) KB): upload it in the repo's Settings > General > Social preview"
