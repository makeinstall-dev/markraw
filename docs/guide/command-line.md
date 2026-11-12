# Command line

## Opening from the Terminal

You can use the standard macOS `open` command:

```bash
# Open a file
open -a "Markraw" README.md

# Open a folder
open -a "Markraw" ~/projects/my-project

# Open multiple files
open -a "Markraw" file1.md file2.md
```

For a shorter command, install the [markraw command line tool](#command-line-tool-markraw).

## Command Line Tool (markraw)

Markraw includes an optional `markraw` command line tool that lets you open files and folders directly from the terminal.

**Installing:**
- From the menu bar: **Markraw > Install Command Line Tool...**
- From Settings: **Settings** (`Cmd + ,`) > **General** tab > **Command Line Tool** section > click **Install**

Installation places the tool at `/usr/local/bin/markraw` and requires an admin password.

**Usage:**
```bash
# Open a file
markraw README.md

# Open a folder
markraw docs/

# Open multiple files and folders
markraw file1.md file2.md docs/

# Launch the app with no arguments
markraw
```

The tool validates that files exist before opening and shows an error message for missing files. If the app itself cannot be found, it prints a helpful message — see [Troubleshooting](troubleshooting.md#markraw-command-shows-app-not-found).

**Uninstalling:**
Open **Settings** (`Cmd + ,`) > **General** tab > **Command Line Tool** section > click **Uninstall**.
