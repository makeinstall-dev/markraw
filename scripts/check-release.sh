#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Checks a release's zip and disk image the way a downloader's Mac will,
# without launching anything: Gatekeeper's verdict (spctl), the stapled
# notarization ticket, and that every executable inside the app (the app, the
# QuickLook extension, anything embedded later) is signed by the same team
# with the hardened runtime and without the get-task-allow entitlement. The
# app is checked in the copy unpacked from the zip and in the one inside the
# disk image, since those are the files that ship. Run by `make package`
# (so `make prepare`) after notarizing, and by `make check-release`.
#
# Usage: scripts/check-release.sh <Markraw-x.y.z.zip> <Markraw-x.y.z.dmg>

set -uo pipefail

zip=${1:?usage: scripts/check-release.sh <zip> <dmg>}
dmg=${2:?usage: scripts/check-release.sh <zip> <dmg>}
for f in "$zip" "$dmg"; do
    [ -f "$f" ] || { echo "check-release: $f not found (run make package)" >&2; exit 1; }
done

work=$(mktemp -d)
mount=
cleanup() {
    [ -n "$mount" ] && hdiutil detach "$mount" -quiet 2>/dev/null
    rm -rf "$work"
}
trap cleanup EXIT

failures=0
ok() { echo "  ok    $1"; }
bad() { echo "  FAIL  $1" >&2; failures=$((failures + 1)); }

# Gatekeeper's verdict must be "accepted" from a notarized Developer ID.
gatekeeper() { # <label> <spctl arguments...>
    local label=$1 out
    shift
    out=$(spctl -a -vv "$@" 2>&1)
    if grep -q ': accepted$' <<<"$out" && grep -q '^source=Notarized Developer ID$' <<<"$out"; then
        ok "$label: accepted, Notarized Developer ID"
    else
        bad "$label: $(tr '\n' ' ' <<<"$out")"
    fi
}

stapled() { # <label> <path>
    if xcrun stapler validate -q "$2" >/dev/null 2>&1; then ok "$1: ticket stapled"; else bad "$1: no stapled ticket"; fi
}

check_app() { # <label> <app>
    local label=$1 app=$2 team count=0 file info
    gatekeeper "$label" "$app"
    stapled "$label" "$app"
    if codesign --verify --deep --strict "$app" 2>"$work/verify"; then
        ok "$label: signature intact"
    else
        bad "$label: $(tr '\n' ' ' <"$work/verify")"
    fi
    team=$(codesign -dvv "$app" 2>&1 | sed -n 's/^TeamIdentifier=//p')
    # Every Mach-O file in the bundle, wherever it is.
    while IFS= read -r -d '' file; do
        file -b "$file" | grep -q 'Mach-O' || continue
        count=$((count + 1))
        info=$(codesign -dvv "$file" 2>&1)
        local name=${file#"$app"/}
        grep -q '^Authority=Developer ID Application: ' <<<"$info" || bad "$label: $name is not signed with a Developer ID"
        [ "$(sed -n 's/^TeamIdentifier=//p' <<<"$info")" = "$team" ] || bad "$label: $name is signed by another team"
        grep -q 'flags=.*runtime' <<<"$info" || bad "$label: $name lacks the hardened runtime"
        grep -q '^Timestamp=' <<<"$info" || bad "$label: $name has no secure timestamp"
        if codesign -d --entitlements - --xml "$file" 2>/dev/null | grep -q 'get-task-allow'; then
            bad "$label: $name has the get-task-allow entitlement"
        fi
    done < <(find "$app" -type f -print0)
    [ "$count" -gt 0 ] || bad "$label: no executable found"
    echo "        $label: $count executable(s) inspected (Developer ID, one team, hardened runtime, timestamp, no get-task-allow)"
}

echo "Checking $zip"
ditto -x -k "$zip" "$work/unzipped"
app=$(find "$work/unzipped" -maxdepth 1 -name '*.app' | head -n 1)
if [ -n "$app" ]; then check_app "zip app" "$app"; else bad "zip: no app inside"; fi

echo "Checking $dmg"
gatekeeper "dmg" -t open --context context:primary-signature "$dmg"
stapled "dmg" "$dmg"
mount="$work/mount"
if hdiutil attach "$dmg" -nobrowse -readonly -noautoopen -mountpoint "$mount" -quiet; then
    app=$(find "$mount" -maxdepth 1 -name '*.app' | head -n 1)
    if [ -n "$app" ]; then check_app "dmg app" "$app"; else bad "dmg: no app inside"; fi
else
    mount=
    bad "dmg: could not be mounted"
fi

if [ "$failures" -gt 0 ]; then
    echo "check-release: $failures problem(s); don't publish these files" >&2
    exit 1
fi
echo "Release files pass Gatekeeper."
