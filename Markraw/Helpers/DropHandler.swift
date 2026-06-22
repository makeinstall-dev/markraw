// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI
import UniformTypeIdentifiers

// MARK: - Helpers

extension View {
    @ViewBuilder
    func if_available_selectionDisabled() -> some View {
        if #available(macOS 14.0, *) {
            self.selectionDisabled()
        } else {
            self
        }
    }
}

// MARK: - Drop handling

let validMarkdownExtensions: Set<String> = ["md", "markdown", "mdown", "mkd"]

func handleFileDrop(_ providers: [NSItemProvider], appState: AppState) {
    for provider in providers {
        provider.loadObject(ofClass: NSURL.self) { reading, _ in
            guard let url = reading as? URL else { return }
            var isDir: ObjCBool = false
            guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) else { return }
            let isValid = isDir.boolValue || validMarkdownExtensions.contains(url.pathExtension.lowercased())
            guard isValid else { return }
            DispatchQueue.main.async {
                appState.handleOpen(url: url)
            }
        }
    }
}
