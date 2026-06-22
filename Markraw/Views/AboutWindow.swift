// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI
import AppKit

// MARK: - About Window

enum AboutWindow {
    static func show() {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 260),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "About Markraw"
        window.center()
        window.isReleasedWhenClosed = false

        let appTheme = AppTheme(rawValue: UserDefaults.standard.string(forKey: "appTheme") ?? "auto") ?? .auto
        let view = NSHostingView(rootView: AboutView(version: version, build: build).preferredColorScheme(appTheme.colorScheme))
        window.contentView = view
        window.makeKeyAndOrderFront(nil)
    }
}

struct AboutView: View {
    let version: String
    let build: String

    var body: some View {
        VStack(spacing: 16) {
            // App icon
            if let icon = NSApp.applicationIconImage {
                Image(nsImage: icon)
                    .resizable()
                    .frame(width: 80, height: 80)
            }

            // App name
            Text("Markraw")
                .font(.title2)
                .fontWeight(.semibold)

            // Version
            Text("Version \(version) (\(build))")
                .font(.caption)
                .foregroundStyle(.secondary)

            // Author
            HStack(spacing: 4) {
                Text("by")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Link("carlosrberto", destination: URL(string: "https://github.com/carlosrberto")!)
                    .font(.caption)
            }

            // GitHub link
            Link("View on GitHub", destination: URL(string: "https://github.com/carlosrberto/markdown-viewer")!)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(24)
        .frame(width: 300, height: 260)
    }
}
