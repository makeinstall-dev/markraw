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
