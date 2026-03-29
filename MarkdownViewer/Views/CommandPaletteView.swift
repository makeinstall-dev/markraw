import SwiftUI

struct CommandPaletteView: View {
    @EnvironmentObject var appState: AppState
    @State private var query = ""
    @State private var selectedIndex = 0
    @State private var arrowMonitor: Any?
    @FocusState private var isSearchFocused: Bool

    private var sortedFiles: [MarkdownFileItem] {
        var files: [MarkdownFileItem] = []
        var seen = Set<URL>()
        // Folder files first, then standalone (deduplicate by URL)
        for folder in appState.openFolders {
            for file in folder.files where seen.insert(file.url).inserted {
                files.append(file)
            }
        }
        for file in appState.standaloneFiles where seen.insert(file.url).inserted {
            files.append(file)
        }
        return files.sorted { a, b in
            let aIsRoot = !a.relativePath.contains("/")
            let bIsRoot = !b.relativePath.contains("/")
            if aIsRoot != bIsRoot { return aIsRoot }
            return a.relativePath.localizedStandardCompare(b.relativePath) == .orderedAscending
        }
    }

    /// Filter files: match query tokens against FILENAME ONLY (not path)
    private var results: [MarkdownFileItem] {
        let trimmed = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !trimmed.isEmpty else { return sortedFiles }

        let tokens = trimmed.split(separator: " ").map(String.init)
        guard !tokens.isEmpty else { return sortedFiles }

        return sortedFiles.filter { file in
            let name = file.url.deletingPathExtension().lastPathComponent.lowercased()
            // ALL tokens must be found in the filename
            return tokens.allSatisfy { name.contains($0) }
        }
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.3)
                .ignoresSafeArea()
                .onTapGesture { dismiss() }

            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.secondary)
                    TextField("Go to file...", text: $query)
                        .textFieldStyle(.plain)
                        .font(.system(size: 16))
                        .focused($isSearchFocused)
                        .onSubmit { openSelected() }
                }
                .padding(12)

                Divider()

                if results.isEmpty {
                    Text("No files found")
                        .foregroundColor(.secondary)
                        .padding(.vertical, 24)
                        .frame(maxWidth: .infinity)
                } else {
                    ScrollViewReader { proxy in
                        ScrollView {
                            VStack(alignment: .leading, spacing: 0) {
                                ForEach(Array(results.enumerated()), id: \.element.id) { index, file in
                                    HStack(spacing: 8) {
                                        Image(systemName: "doc.text")
                                            .font(.system(size: 12))
                                            .foregroundColor(.blue)
                                            .frame(width: 18)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(file.url.deletingPathExtension().lastPathComponent)
                                                .font(.system(size: 13))
                                                .lineLimit(1)
                                            if file.relativePath.contains("/") {
                                                Text(file.relativePath)
                                                    .font(.system(size: 10))
                                                    .foregroundColor(.secondary)
                                                    .lineLimit(1)
                                            }
                                        }
                                        Spacer()
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 5)
                                    .background(index == selectedIndex ? Color.accentColor.opacity(0.15) : .clear)
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        selectedIndex = index
                                        openSelected()
                                    }
                                    .id(index)
                                }
                            }
                        }
                        .frame(maxHeight: 300)
                        .onChange(of: selectedIndex) { idx in
                            withAnimation { proxy.scrollTo(idx, anchor: .center) }
                        }
                    }
                }
            }
            .background(Color(.windowBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(Color.primary.opacity(0.15), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.3), radius: 20, y: 10)
            .frame(width: 500)
            .padding(.top, 60)
            .frame(maxHeight: .infinity, alignment: .top)
            .contentShape(Rectangle())
            .onTapGesture {}
        }
        .onAppear {
            selectedIndex = 0
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                isSearchFocused = true
            }
            arrowMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                switch event.keyCode {
                case 126: // Up
                    if self.selectedIndex > 0 { self.selectedIndex -= 1 }
                    return nil
                case 125: // Down
                    if self.selectedIndex < self.results.count - 1 { self.selectedIndex += 1 }
                    return nil
                case 53: // Escape
                    self.dismiss()
                    return nil
                default:
                    return event
                }
            }
        }
        .onDisappear {
            if let monitor = arrowMonitor {
                NSEvent.removeMonitor(monitor)
                arrowMonitor = nil
            }
        }
        .onChange(of: query) { _ in
            selectedIndex = 0
        }
    }

    private func openSelected() {
        guard !results.isEmpty, selectedIndex < results.count else { return }
        let file = results[selectedIndex]
        appState.selectFile(file.url)
        dismiss()
    }

    private func dismiss() {
        appState.showCommandPalette = false
    }
}
