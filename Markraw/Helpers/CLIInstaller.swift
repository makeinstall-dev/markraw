// SPDX-License-Identifier: GPL-3.0-or-later

import AppKit

// MARK: - CLI Installer

enum CLIInstaller {
    static let commandName = "markraw"
    static let installPath = "/usr/local/bin/\(commandName)"

    static var isInstalled: Bool {
        FileManager.default.fileExists(atPath: installPath)
    }

    static var scriptContent: String {
        """
        #!/bin/bash
        # markraw — Markraw command line tool
        # Opens files and folders in Markraw.
        #
        # Usage:
        #   markraw README.md
        #   markraw docs/
        #   markraw file1.md file2.md folder/

        APP_NAME="Markraw"

        open_markraw() {
            open -a "$APP_NAME" "$@" 2>/dev/null && return
            echo "Error: Markraw app not found. Make sure it has been launched at least once." >&2
            exit 1
        }

        if [ $# -eq 0 ]; then
            open_markraw
        else
            for arg in "$@"; do
                # Resolve to absolute path
                if [ -e "$arg" ]; then
                    abs="$(cd "$(dirname "$arg")" 2>/dev/null && pwd)/$(basename "$arg")"
                    open_markraw "$abs"
                else
                    echo "Error: $arg not found" >&2
                fi
            done
        fi
        """
    }

    static func install() {
        // Check if already installed
        if isInstalled {
            let current = (try? String(contentsOfFile: installPath, encoding: .utf8)) ?? ""
            if current.contains("Markraw") {
                showAlert(
                    title: "Already Installed",
                    message: "The `\(commandName)` command is already installed at \(installPath).\n\nUsage:\n  markraw README.md\n  markraw docs/",
                    style: .informational
                )
                return
            }
            // Different tool at same path
            let overwrite = showConfirm(
                title: "File Exists",
                message: "A different file already exists at \(installPath). Do you want to replace it with the Markraw CLI tool?"
            )
            if !overwrite { return }
        }

        // Ensure /usr/local/bin exists
        let binDir = "/usr/local/bin"
        if !FileManager.default.fileExists(atPath: binDir) {
            runPrivileged("mkdir -p \(binDir)")
        }

        // Write script via privileged helper (needs admin password)
        let tempPath = NSTemporaryDirectory() + commandName
        do {
            try scriptContent.write(toFile: tempPath, atomically: true, encoding: .utf8)
        } catch {
            showAlert(title: "Error", message: "Failed to create temporary file: \(error.localizedDescription)", style: .critical)
            return
        }

        let cp = shellQuote(tempPath)
        let dst = shellQuote(installPath)
        let success = runPrivileged("cp \(cp) \(dst) && chmod +x \(dst)")
        try? FileManager.default.removeItem(atPath: tempPath)

        if success {
            showAlert(
                title: "Installed",
                message: "The `\(commandName)` command has been installed.\n\nUsage:\n  markraw README.md\n  markraw path/to/folder/\n  markraw file1.md file2.md",
                style: .informational
            )
        }
    }

    static func uninstall() {
        guard isInstalled else { return }
        let success = runPrivileged("rm \(shellQuote(installPath))")
        if success {
            showAlert(
                title: "Uninstalled",
                message: "The `\(commandName)` command has been removed.",
                style: .informational
            )
        }
    }

    /// Wrap a path in single quotes for the shell, escaping any embedded single
    /// quotes (`'` -> `'\''`). Prevents the privileged `do shell script` from
    /// breaking out if a path (e.g. an env-controlled NSTemporaryDirectory)
    /// contains quotes or shell metacharacters.
    private static func shellQuote(_ s: String) -> String {
        "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    @discardableResult
    private static func runPrivileged(_ command: String) -> Bool {
        // Escape for the AppleScript string literal: backslash first, then quote.
        let escaped = command
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let script = "do shell script \"\(escaped)\" with administrator privileges"
        guard let appleScript = NSAppleScript(source: script) else { return false }
        var error: NSDictionary?
        appleScript.executeAndReturnError(&error)
        if let error {
            let message = error[NSAppleScript.errorMessage] as? String ?? "Unknown error"
            if !message.contains("User canceled") {
                showAlert(title: "Error", message: message, style: .critical)
            }
            return false
        }
        return true
    }

    private static func showAlert(title: String, message: String, style: NSAlert.Style) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = style
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    private static func showConfirm(title: String, message: String) -> Bool {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Replace")
        alert.addButton(withTitle: "Cancel")
        return alert.runModal() == .alertFirstButtonReturn
    }
}
