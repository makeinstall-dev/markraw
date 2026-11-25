#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Regenerate docs/screenshots/ from the running app (`make screenshots`).
#
# Builds the MarkrawScreenshots UI tests in the Screenshots configuration
# (separate bundle ids), checks the built app's id BEFORE running anything,
# runs the tests, exports their attachments and copies each expected shot to
# docs/screenshots/<name>.png. Everything else lives in build/screenshots/
# (gitignored, its own DerivedData). On exit, success or not, the built app,
# its QuickLook extension and the test runner are unregistered from Launch
# Services / pluginkit, so Finder never picks the screenshot build's
# extension for .md previews, and the UI-test defaults suite and the screenshot
# app's own defaults domain (its saved window frames) are deleted.
# After a killed run, `make screenshots-clean` does the same.
#
# With UI_TESTS=<class> (`make ui-test TESTS=<class>`) it runs that test
# class of MarkrawScreenshots instead, with the same build, id check and
# cleanup, and leaves its attachments in build/screenshots/attachments; docs/
# is untouched. Without it, only ScreenshotTests runs.
#
# See docs/decisions/0013 for the isolation rules.
set -euo pipefail

cd "$(dirname "$0")/.."

EXPECTED_ID=com.carlosroberto.markraw.screenshots
OUT_DIR=build/screenshots
DD="$OUT_DIR/dd"
PRODUCTS="$DD/Build/Products/Screenshots"
APP="$PRODUCTS/Markraw.app"
APPEX="$APP/Contents/PlugIns/QuickLookExtension.appex"
RUNNER="$PRODUCTS/MarkrawScreenshots-Runner.app"
RESULT="$OUT_DIR/run.xcresult"
EXPORT="$OUT_DIR/attachments"
DEST=docs/screenshots
LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister

# One per test in MarkrawScreenshots/ScreenshotTests.swift. A shot missing
# from the run fails the script, so a skipped test can't leave a stale image.
SHOTS=(
    welcome-light welcome-dark
    preview-basics-light preview-basics-dark
    edit-light edit-dark
    split-light split-dark
    toc-light toc-dark
    sample-code-light sample-code-dark
    sample-tables-light sample-tables-dark
    sample-images-light sample-images-dark
    sample-diagrams-light sample-diagrams-dark
    sample-math-light sample-math-dark
    sample-alerts-light sample-alerts-dark
    sample-front-matter-light sample-front-matter-dark
    sample-page-breaks-light sample-page-breaks-dark
    settings-appearance-light
)

# Widest image kept; wider ones are resampled (2x Retina pixels otherwise).
MAX_WIDTH=2560

command -v jq >/dev/null || { echo "screenshots: jq not found (brew install jq)" >&2; exit 1; }

xcb() {
    xcodebuild -project Markraw.xcodeproj -scheme MarkrawScreenshots \
        -configuration Screenshots -destination 'platform=macOS' \
        -derivedDataPath "$DD" "$@"
}

cleanup() {
    # The app's throwaway UI-test suite (it's emptied at each launch anyway).
    defaults delete com.carlosroberto.markraw.uitest >/dev/null 2>&1 || true
    rm -f "$HOME/Library/Preferences/com.carlosroberto.markraw.uitest.plist"
    # The screenshot app's own domain, where AppKit saves its window frames.
    # Never the real app's com.carlosroberto.markraw.
    defaults delete com.carlosroberto.markraw.screenshots >/dev/null 2>&1 || true
    rm -f "$HOME/Library/Preferences/com.carlosroberto.markraw.screenshots.plist"
    if [ -d "$APPEX" ]; then pluginkit -r "$APPEX" 2>/dev/null || true; fi
    for bundle in "$APP" "$RUNNER"; do
        if [ -d "$bundle" ]; then "$LSREGISTER" -u "$bundle" 2>/dev/null || true; fi
    done
}
trap cleanup EXIT

rm -rf "$RESULT" "$EXPORT"

echo "==> Building the UI tests (Screenshots configuration)"
xcb build-for-testing

echo "==> Checking the built app's bundle id"
ID=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")
if [ "$ID" != "$EXPECTED_ID" ]; then
    echo "screenshots: built app is '$ID', expected '$EXPECTED_ID'; not running it." >&2
    exit 1
fi

UI_TESTS=${UI_TESTS:-}
echo "==> Running the UI tests (${UI_TESTS:-ScreenshotTests})"
status=0
xcb test-without-building -resultBundlePath "$RESULT" \
    -only-testing:"MarkrawScreenshots/${UI_TESTS:-ScreenshotTests}" || status=$?

echo "==> Exporting attachments"
xcrun xcresulttool export attachments --path "$RESULT" --output-path "$EXPORT"

if [ -n "$UI_TESTS" ]; then
    echo "==> Attachments in $EXPORT (names in $EXPORT/manifest.json)"
    exit "$status"
fi
[ "$status" -eq 0 ] || exit "$status"

# manifest.json maps the exported (generated) file names back to the
# attachment names: "preview-basics-light_0_<UUID>.png" → preview-basics-light.
mkdir -p "$DEST"
missing=0
for shot in "${SHOTS[@]}"; do
    file=$(jq -r --arg shot "$shot" '
        [.[].attachments[]
         | select((.suggestedHumanReadableName // "")
                  | sub("(_[0-9]+_[0-9A-Fa-f-]{36})?\\.[A-Za-z]+$"; "") == $shot)
         | .exportedFileName][0] // empty' "$EXPORT/manifest.json")
    if [ -z "$file" ]; then
        echo "screenshots: no attachment named '$shot' in the run" >&2
        missing=1
        continue
    fi
    target="$DEST/$shot.png"
    sips -s format png "$EXPORT/$file" --out "$target" >/dev/null
    width=$(sips -g pixelWidth "$target" | awk '/pixelWidth/ {print $2}')
    if [ "$width" -gt "$MAX_WIDTH" ]; then
        sips --resampleWidth "$MAX_WIDTH" "$target" >/dev/null
    fi
    echo "  $target ($(sips -g pixelWidth -g pixelHeight "$target" | awk '/pixel/ {printf "%s ", $2}'| sed 's/ $//; s/ /x/'))"
done
[ "$missing" -eq 0 ] || exit 1

# A window screenshot is the window's rectangle of the screen, so the desktop
# shows outside its rounded corners: make that area transparent. The radii
# are macOS 26's, in points (the main window 26, the Settings window 13;
# measured from the light shots, where the corner stands out); another macOS
# version may draw others. The edge is cut 1 point in, where the window's
# antialiased border was drawn over the desktop. Pixels per point come from
# the main window, which the tests open 1280 points wide.
echo "==> Rounding the window corners"
scale=$(( $(sips -g pixelWidth "$DEST/welcome-light.png" | awk '/pixelWidth/ {print $2}') / 1280 ))
main=() settings=()
for shot in "${SHOTS[@]}"; do
    case "$shot" in
        settings-*) settings+=("$DEST/$shot.png") ;;
        *) main+=("$DEST/$shot.png") ;;
    esac
done
# (bash 3.2 with set -u: an empty array is "unbound", so check the count)
[ ${#main[@]} -eq 0 ] || swift scripts/round-corners.swift $((26 * scale)) "$scale" "${main[@]}"
[ ${#settings[@]} -eq 0 ] || swift scripts/round-corners.swift $((13 * scale)) "$scale" "${settings[@]}"
# The README's copy, with an edge and a small shadow (the website draws its
# own around docs/screenshots, so those stay unframed).
echo "==> Framing the README's screenshot"
swift scripts/frame-screenshot.swift "$scale" "$DEST/toc-light.png" docs/readme-screenshot.png
echo "==> Done: ${#SHOTS[@]} screenshots in $DEST"
