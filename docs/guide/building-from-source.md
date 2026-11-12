# Building from source

## Prerequisites

- **macOS 13.3+** (Ventura 13.3 or later)
- **Xcode 15+** — install from the [Mac App Store](https://apps.apple.com/app/xcode/id497799835)
- **xcodegen** — install via Homebrew:
  ```bash
  brew install xcodegen
  ```

  If you don't have Homebrew, install it first:
  ```bash
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  ```

## Clone and Build

The simplest path is the project's `Makefile` (run `make help` to list every target):

```bash
# Clone the repository
git clone https://github.com/carlosrberto/markraw-app.git
cd markraw-app

# First-time setup: installs xcodegen, git hooks, and generates the Xcode project
make setup

# Build and run from the terminal
make run

# ...or open in Xcode (then Cmd+R)
make open
```

In Xcode, make sure the **Markraw** scheme is selected (top center, next to the play button), then press `Cmd + R` to build and run.

## Build via Command Line

If you prefer not to use the Xcode GUI, the `Makefile` wraps the common tasks:

```bash
make build          # Build debug
make build-release  # Build universal (arm64 + x86_64) release
make run            # Build + launch from the terminal
make test           # Run the unit test suite
make generate       # Regenerate the Xcode project after editing project.yml
```

Run `make help` to see all targets (versioning, packaging, icon, QuickLook, etc.).

## Installing the Built App

Copy a release build straight into `/Applications`:

```bash
make install
```

Or build a distributable archive / installer:

```bash
make dist   # Markraw-<version>.zip
make dmg    # drag-to-Applications Markraw-<version>.dmg
```

## Regenerating the Screenshots

The images in [`docs/screenshots/`](../screenshots/) come from the app itself:

```bash
make screenshots
```

It needs Xcode 16 or later (for `xcresulttool export attachments`). It runs the `MarkrawScreenshots` UI tests, one per screenshot, against the documents in [`samples/`](../../samples/), and copies the results into `docs/screenshots/`. It takes about three minutes; leave the Mac alone while it runs, since the tests drive real windows.

- **Your own Markraw is never touched.** The tests run a separate build (bundle id `com.carlosroberto.markraw.screenshots`) with throwaway preferences, no session restore, and nothing left registered with Finder or QuickLook afterwards. If a run is killed, `make screenshots-clean` unregisters that build.
- **Automation Mode.** UI tests need macOS Automation Mode. On a Mac where enabling it requires authentication, the first run asks for Touch ID or your password; approve it with the Mac unlocked and nothing else asking for authentication, or the request is cancelled and the run fails with *"Authentication canceled. System authentication is running."* To allow it without asking, `sudo automationmodetool enable-automationmode-without-authentication` (your call).
- **Resolution.** Shots are taken at the window's display scale: 2560 × 1600 pixels on a Retina display, 1280 × 800 on a 1× display.
- **Run to run,** the shots look the same, but aren't byte-identical: the window's rounded corners, its edge and the translucent title bar show whatever is behind the window, and editor text antialiasing can vary slightly.
- **Adding a screenshot:** add a test to `MarkrawScreenshots/ScreenshotTests.swift` and its name to `SHOTS` in `scripts/screenshots.sh`; the run fails if a listed shot is missing.
