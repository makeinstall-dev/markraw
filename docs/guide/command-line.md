# Command line

You can open files and folders in Markraw from Terminal, with the `open` command that comes with macOS or with Markraw's own `markraw` command.

## Opening from the Terminal

macOS's `open -a` command opens files in the app you name:

```bash
# Open a file
open -a "Markraw" README.md

# Open a folder
open -a "Markraw" ~/projects/my-project

# Open several files
open -a "Markraw" file1.md file2.md
```

For a shorter command, install the [markraw command line tool](#command-line-tool-markraw).

## Command Line Tool (markraw)

The `markraw` command is an optional extra that opens files and folders in Markraw.

**To install it,** either:
- choose **Markraw > Install Command Line Tool...**, or
- open **Settings** (`Cmd + ,`), click **General**, and in the **Command Line Tool** section click **Install `markraw` Command**.

It's installed at `/usr/local/bin/markraw`, and macOS asks for an administrator password.

**To use it:**
```bash
# Open a file
markraw README.md

# Open a folder
markraw docs/

# Open several files and folders
markraw file1.md file2.md docs/

# Open Markraw with nothing else
markraw
```

If a file you name doesn't exist, `markraw` says so instead of opening it. If it can't find the Markraw app, it tells you; see [markraw command shows "app not found"](troubleshooting.md#markraw-command-shows-app-not-found).

**To uninstall it,** open **Settings** (`Cmd + ,`), click **General**, and in the **Command Line Tool** section click **Uninstall**.
