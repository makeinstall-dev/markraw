#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Unregisters every Markraw build from Launch Services and its QuickLook
# extension from PlugInKit, except installed copies: in /Applications or
# ~/Applications, or at the top of a mounted disk image (/Volumes/<name>/).
# A checkout on an external disk (/Volumes/<disk>/…/DerivedData) is a build,
# so it's unregistered. Building registers each app (and the
# Sparkle Updater.app inside it); deleting the build doesn't unregister it,
# so old builds pile up and can claim .md files or Finder's spacebar
# preview. Run by `make clean` before it deletes DerivedData.
#
# Usage: scripts/unregister-builds.sh [-n]   (-n: list them, change nothing)

set -euo pipefail

LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
DRY_RUN=0
[ "${1:-}" = "-n" ] && DRY_RUN=1

kept() {
    case "$1" in /Applications/*|"$HOME"/Applications/*) return 0;; esac
    [[ "$1" =~ ^/Volumes/[^/]+/[^/]+\.app(/|$) ]]
}

# A failing lsregister or pluginkit skips that part with a warning (awk runs
# with LC_ALL=C, so an invalid UTF-8 byte in the dump can't stop it); make
# clean still goes on to delete DerivedData.
dump=$("$LSREGISTER" -dump 2>/dev/null) || { echo "unregister-builds: lsregister -dump failed; Launch Services left as is" >&2; dump=""; }
plugins=$(pluginkit -mvA 2>/dev/null) || { echo "unregister-builds: pluginkit -mvA failed; QuickLook extensions left as is" >&2; plugins=""; }

# Every registered bundle whose identifier is Markraw's (the app, the
# Screenshots builds, the UI-test runner), plus anything registered inside
# one of them (Sparkle's Updater.app, the QuickLook extension). The dump's
# records are separated by lines of dashes; a path line ends in " (0x…)".
apps=$(printf '%s\n' "$dump" | LC_ALL=C awk '
    /^-{20,}/ { flush(); next }
    /^path:/ { p = $0; sub(/^path:[ \t]+/, "", p); sub(/ \(0x[0-9a-f]+\)$/, "", p); next }
    /^identifier:/ { id = $2; next }
    function flush() {
        if (p != "") { all[p] = 1; if (id ~ /^com\.carlosroberto\.markraw/ && p ~ /\.app$/) root[p] = 1 }
        p = ""; id = ""
    }
    END {
        flush()
        for (q in all) {
            if (q in root) { print q; continue }
            for (r in root) if (index(q, r "/") == 1) { print q; break }
        }
    }' | sort -u)

# QuickLook extensions PlugInKit still lists (they can outlive the app's
# Launch Services record).
appexes=$(printf '%s\n' "$plugins" | LC_ALL=C awk -F '\t' '/com\.carlosroberto\.markraw.*\.quicklook/ { print $NF }' | sort -u)

count=0
while IFS= read -r appex; do
    if [ -z "$appex" ] || kept "$appex"; then continue; fi
    echo "  pluginkit -r $appex"
    [ "$DRY_RUN" = 1 ] || pluginkit -r "$appex" 2>/dev/null || true
    count=$((count + 1))
done <<< "$appexes"

while IFS= read -r app; do
    if [ -z "$app" ] || kept "$app"; then continue; fi
    echo "  lsregister -u $app"
    [ "$DRY_RUN" = 1 ] || "$LSREGISTER" -u "$app" 2>/dev/null || true
    count=$((count + 1))
done <<< "$apps"

if [ "$count" = 0 ]; then
    echo "unregister-builds: no Markraw builds registered outside /Applications"
elif [ "$DRY_RUN" = 1 ]; then
    echo "unregister-builds: would unregister $count (dry run)"
else
    echo "unregister-builds: unregistered $count"
fi
