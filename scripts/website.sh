#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Builds the website (Tailwind's CSS, then Hugo) and prints a short report:
# Hugo's errors and warnings (deduplicated, paths relative to the repo, no
# Go stack trace), the result with its time, the page and file counts, and
# where the site went. The tools' full output goes to
# build/website-<mode>.log. Run by `make website` and `make website-check`;
# the same idea as scripts/build.sh.
#
# Usage: scripts/website.sh build   (into website/public; SITE_URL=… sets the base URL)
#        scripts/website.sh check   (into a temporary folder, failing on any warning)
#        VERBOSE=1 scripts/website.sh …   (the tools' output as is)

set -uo pipefail

cd "$(dirname "$0")/.." || exit 1

mode=${1:?usage: scripts/website.sh <build|check>}
site_url=${SITE_URL:-http://localhost:1414/}

case $mode in
    build)
        dest=public
        hugo_args=(--gc --minify --baseURL "$site_url")
        ;;
    check)
        dest=$(mktemp -d)
        trap 'rm -rf "$dest"' EXIT
        hugo_args=(--gc --minify --panicOnWarning --destination "$dest")
        ;;
    *)
        echo "usage: scripts/website.sh <build|check>" >&2
        exit 2
        ;;
esac

tailwind=(tailwindcss -i assets/css/main.css -o assets/css/tailwind.css --minify)
hugo=(hugo "${hugo_args[@]}")

if [ "${VERBOSE:-0}" = 1 ]; then
    cd website && "${tailwind[@]}" && exec "${hugo[@]}"
fi

mkdir -p build
log="$PWD/build/website-$mode.log"

if [ -t 1 ]; then
    green=$'\e[32m' red=$'\e[31m' yellow=$'\e[33m' dim=$'\e[2m' bold=$'\e[1m' reset=$'\e[0m'
else
    green='' red='' yellow='' dim='' bold='' reset=''
fi

now() { perl -MTime::HiRes=time -e 'printf "%.1f", time'; }

if [ "$mode" = check ]; then
    echo "${dim}Checking the website: build into a temporary folder, failing on any warning (full output: build/website-$mode.log)${reset}"
else
    echo "${dim}Building the website (full output: build/website-$mode.log)${reset}"
fi
start=$(now)
summary=$(mktemp)

# Both tools' output goes to the log; Tailwind's only reaches the screen if
# it fails, since a CSS error stops before Hugo runs.
(
    cd website || exit 1
    echo "\$ ${tailwind[*]}"
    "${tailwind[@]}" 2>&1 || { echo "MARKRAW_TAILWIND_FAILED"; exit 1; }
    echo "\$ ${hugo[*]}"
    "${hugo[@]}" 2>&1
) | tee "$log" | LC_ALL=C awk \
    -v root="$PWD" -v home="$HOME" -v summary="$summary" \
    -v red="$red" -v yellow="$yellow" -v reset="$reset" '
    function report(text, is_error) {
        if (seen[text]++) return
        gsub(root "/", "", text)
        gsub(home "/", "~/", text)
        print (is_error ? red "error: " : yellow "warning: ") text reset
        if (is_error) errors++; else warnings++
    }
    /^MARKRAW_TAILWIND_FAILED$/ { tailwind_failed = 1; next }
    # Hugo: "ERROR message" and "WARN  message".
    /^ERROR / {
        text = $0; sub(/^ERROR +/, "", text)
        # The closing line repeats the count of what was already shown.
        if (text ~ /^error building site: logged [0-9]+ error/) next
        report(text, 1); next
    }
    /^WARN / { text = $0; sub(/^WARN +/, "", text); report(text, 0); next }
    # With --panicOnWarning, Hugo panics on the first warning, already
    # shown above; the panic line and the Go stack trace after it are left
    # in the log.
    /^panic: / { panicked = 1; next }
    # The stats table: " Pages            │ 19 "
    /│/ {
        split($0, cols, "│"); name = cols[1]; value = cols[2]
        gsub(/^ +| +$/, "", name); gsub(/ /, "", value)
        if (name == "Pages") pages = value
        else if (name == "Static files") statics = value
        else if (name == "Processed images") images = value
        next
    }
    END {
        printf "%d|%d|%s|%s|%s|%d|%d\n", errors, warnings, pages, statics, images, tailwind_failed, panicked > summary
    }'
status=${PIPESTATUS[0]}
elapsed=$(perl -e 'printf "%.1f", $ARGV[1] - $ARGV[0]' "$start" "$(now)")

IFS='|' read -r errors warnings pages statics images tailwind_failed panicked < "$summary" 2>/dev/null || true
rm -f "$summary"

plural() { [ "$1" = 1 ] && echo "$1 $2" || echo "$1 $2s"; }

counts=""
[ -n "${pages:-}" ] && counts=": $(plural "$pages" page), $(plural "${statics:-0}" "static file"), $(plural "${images:-0}" "processed image")"
warned=$([ "${warnings:-0}" -gt 0 ] && echo ", ${yellow}$(plural "$warnings" warning)${reset}" || true)

if [ "$status" -eq 0 ]; then
    if [ "$mode" = check ]; then
        echo "${bold}${green}✓ Website check passed${reset} in ${elapsed}s${counts}${warned}"
    else
        echo "${bold}${green}✓ Website built${reset} in ${elapsed}s${counts}${warned}"
        echo "  ${dim}website/public (base URL $site_url)${reset}"
    fi
    exit 0
fi

if [ "${tailwind_failed:-0}" = 1 ]; then
    echo "${bold}${red}✗ Website $mode failed${reset} after ${elapsed}s: tailwindcss couldn't build the CSS"
    echo "${dim}Tailwind's output:${reset}"
    sed -n '2,/^MARKRAW_TAILWIND_FAILED$/p' "$log" |
        grep -vE '^(MARKRAW_TAILWIND_FAILED|≈ tailwindcss .*|[[:space:]]*)$' |
        sed -e "s|$PWD/||g" -e "s|$HOME/|~/|g" -e $'s/\x1b\[[0-9;]*m//g' | tail -20
    exit "$status"
fi

# In the check a warning is fatal: Hugo panics, or a template's warnf
# becomes an error.
if [ "$mode" = check ] && { [ "${panicked:-0}" = 1 ] || [ "${warnings:-0}" -gt 0 ]; }; then
    reason=": a warning fails the check (--panicOnWarning)"
else
    reason=""
fi
failed=$([ "${errors:-0}" -gt 0 ] && echo ", ${red}$(plural "$errors" error)${reset}" || true)
echo "${bold}${red}✗ Website $mode failed${reset} after ${elapsed}s${reason}${failed}${warned}"
# A failure with no error or warning line to show: print the end of the log.
if [ "${errors:-0}" -eq 0 ] && [ "${warnings:-0}" -eq 0 ]; then
    echo "${dim}Last lines of build/website-$mode.log:${reset}"
    tail -20 "$log"
fi
exit "$status"
