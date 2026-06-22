// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI

struct QuickOpenView: View {
    @EnvironmentObject var appState: AppState
    @State private var query = ""
    @State private var selectedIndex = 0
    @State private var arrowMonitor: Any?
    @State private var clickMonitor: Any?
    @State private var isMouseOverPanel = false
    @FocusState private var isSearchFocused: Bool

    private var sortedFiles: [MarkdownFileItem] {
        var files: [MarkdownFileItem] = []
        var seen = Set<URL>()
        for folder in appState.openFolders {
            for file in folder.files where file.isMarkdown && seen.insert(file.url).inserted {
                files.append(file)
            }
        }
        for file in appState.standaloneFiles where file.isMarkdown && seen.insert(file.url).inserted {
            files.append(file)
        }
        return files.sorted { a, b in
            let aIsRoot = !a.relativePath.contains("/")
            let bIsRoot = !b.relativePath.contains("/")
            if aIsRoot != bIsRoot { return aIsRoot }
            return a.relativePath.localizedStandardCompare(b.relativePath) == .orderedAscending
        }
    }

    private var results: [MarkdownFileItem] {
        let trimmed = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !trimmed.isEmpty else { return sortedFiles }

        let tokens = trimmed.split(separator: " ").map(String.init)
        guard !tokens.isEmpty else { return sortedFiles }

        return sortedFiles.filter { file in
            let name = file.url.deletingPathExtension().lastPathComponent.lowercased()
            return tokens.allSatisfy { name.contains($0) }
        }
    }

    var body: some View {
        ZStack {
            // Background (click-to-dismiss handled by mouse monitor)
            Color.black.opacity(0.001)

            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.secondary)
                        .font(.system(size: 14))
                    TextField("Go to file...", text: $query)
                        .textFieldStyle(.plain)
                        .font(.system(size: 15))
                        .focused($isSearchFocused)
                        .onSubmit { openSelected() }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)

                Divider()

                if results.isEmpty {
                    HStack {
                        Spacer()
                        Text("No files found")
                            .font(.system(size: 13))
                            .foregroundColor(.secondary)
                        Spacer()
                    }
                    .padding(.vertical, 20)
                } else {
                    ScrollViewReader { proxy in
                        ScrollView {
                            VStack(alignment: .leading, spacing: 0) {
                                ForEach(Array(results.enumerated()), id: \.element.id) { index, file in
                                    QuickOpenRow(
                                        file: file,
                                        isSelected: index == selectedIndex
                                    )
                                    .id(index)
                                    .onTapGesture {
                                        selectedIndex = index
                                        openSelected()
                                    }
                                }
                            }
                        }
                        .frame(maxHeight: 280)
                        .onChange(of: selectedIndex) { idx in
                            withAnimation { proxy.scrollTo(idx, anchor: .center) }
                        }
                    }
                }
            }
            .background(Color(.windowBackgroundColor))
            .clipShape(
                UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 8, bottomTrailingRadius: 8, topTrailingRadius: 0)
            )
            .overlay(
                UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 8, bottomTrailingRadius: 8, topTrailingRadius: 0)
                    .strokeBorder(Color.primary.opacity(0.15), lineWidth: 1)
                    .padding(.top, -1) // hide top border behind toolbar
            )
            .shadow(color: .black.opacity(0.25), radius: 12, y: 4)
            .frame(width: 500)
            .onHover { isMouseOverPanel = $0 }
            .padding(.top, 0)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .onTapGesture {}
        }
        .onAppear {
            selectedIndex = 0
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                isSearchFocused = true
            }
            arrowMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                switch event.keyCode {
                case 126:
                    if self.selectedIndex > 0 { self.selectedIndex -= 1 }
                    return nil
                case 125:
                    if self.selectedIndex < self.results.count - 1 { self.selectedIndex += 1 }
                    return nil
                case 53:
                    self.dismiss()
                    return nil
                default:
                    return event
                }
            }

            // Click outside panel to dismiss (uses hover tracking)
            clickMonitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { event in
                if !self.isMouseOverPanel {
                    self.dismiss()
                }
                return event
            }
        }
        .onDisappear {
            if let monitor = arrowMonitor {
                NSEvent.removeMonitor(monitor)
                arrowMonitor = nil
            }
            if let monitor = clickMonitor {
                NSEvent.removeMonitor(monitor)
                clickMonitor = nil
            }
        }
        .onChange(of: query) { _ in
            selectedIndex = 0
        }
    }

    private func openSelected() {
        guard !results.isEmpty, selectedIndex < results.count else { return }
        appState.selectFile(results[selectedIndex].url)
        dismiss()
    }

    private func dismiss() {
        appState.showCommandPalette = false
    }
}

// MARK: - Quick Open Row

struct QuickOpenRow: View {
    let file: MarkdownFileItem
    let isSelected: Bool

    private var fileName: String {
        file.url.deletingPathExtension().lastPathComponent
    }

    private var hasPath: Bool {
        file.relativePath.contains("/")
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "doc.text")
                .font(.system(size: 11))
                .foregroundColor(.secondary)
                .frame(width: 16)

            VStack(alignment: .leading, spacing: 0) {
                Text(fileName)
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                if hasPath {
                    Text(file.relativePath)
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }
            }

            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, hasPath ? 5 : 7)
        .background(isSelected ? Color.accentColor.opacity(0.12) : .clear)
        .contentShape(Rectangle())
    }
}
