#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Re-signs the helpers inside the app's Sparkle.framework with the release's
# Developer ID, then re-seals the app. Xcode signs the embedded framework but
# leaves Installer.xpc, Downloader.xpc, Autoupdate and Updater.app with
# Sparkle's own ad hoc signature, which notarization rejects. The commands and
# their order are Sparkle's own (sparkle-project.org/documentation/sandboxing/,
# "Code Signing"): inside out, the hardened runtime on each, Downloader.xpc
# keeping the entitlements Sparkle gave it, never --deep. Run by `make dist`,
# `make dmg`, `make package` and `make prepare` between the build and
# notarization, when SIGN_IDENTITY is set; does nothing without the framework.
#
# Usage: scripts/sign-sparkle.sh <Markraw.app> <signing identity>

set -euo pipefail

app=${1:?usage: scripts/sign-sparkle.sh <app> <signing identity>}
identity=${2:?usage: scripts/sign-sparkle.sh <app> <signing identity>}

sparkle="$app/Contents/Frameworks/Sparkle.framework"
if [ ! -d "$sparkle" ]; then
    echo "No Sparkle.framework in $(basename "$app"); nothing to re-sign"
    exit 0
fi

sign() { codesign --force --timestamp --options runtime --sign "$identity" "$@"; }

helpers="$sparkle/Versions/B"
sign "$helpers/XPCServices/Installer.xpc"
sign --preserve-metadata=entitlements "$helpers/XPCServices/Downloader.xpc"
sign "$helpers/Autoupdate"
sign "$helpers/Updater.app"
sign "$sparkle"

# The app's seal covers the framework's signature, so it is redone, keeping
# what Xcode signed it with (its entitlements, requirements and flags).
sign --preserve-metadata=entitlements,requirements,flags "$app"
codesign --verify --deep --strict "$app"
echo "Re-signed Sparkle's helpers and the app with $identity"
