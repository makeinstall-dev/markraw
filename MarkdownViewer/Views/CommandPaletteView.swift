import SwiftUI

struct CommandPaletteView: View {
    @EnvironmentObject var appState: AppState
    @State private var query = ""
    @State private var selectedIndex = 0
    @FocusState private var isSearchFocused: Bool

    private var allFiles: [MarkdownFileItem] {
        var files: [MarkdownFileItem] = []
        for folder in appState.openFolders {
            files.append(contentsOf: folder.files)
        }
        files.append(contentsOf: appState.standaloneFiles)
        return files
    }

    private var filteredFiles: [(file: MarkdownFileItem, score: Int)] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty {
            return allFiles.map { ($0, 0) }
        }
        return allFiles.compactMap { file in
            let result = fuzzyMatch(query: trimmed, candidate: file.relativePath)
            guard result.matches else { return nil }
            return (file, result.score)
        }
        .sorted { $0.score > $1.score }
    }

    var body: some View {
        ZStack {
            // Dimmed background
            Color.black.opacity(0.3)
                .ignoresSafeArea()
                .onTapGesture {
                    dismiss()
                }

            VStack(spacing: 0) {
                // Search field
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField("Go to file...", text: $query)
                        .textFieldStyle(.plain)
                        .font(.system(size: 16))
                        .focused($isSearchFocused)
                        .onSubmit {
                            openSelected()
                        }
                }
                .padding(12)

                Divider()

                // Results
                if filteredFiles.isEmpty {
                    VStack(spacing: 8) {
                        Text("No files found")
                            .foregroundStyle(.secondary)
                            .font(.body)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                } else {
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 0) {
                                ForEach(Array(filteredFiles.enumerated()), id: \.element.file.id) { index, item in
                                    CommandPaletteRow(
                                        fileName: item.file.url.deletingPathExtension().lastPathComponent,
                                        relativePath: item.file.relativePath,
                                        isSelected: index == selectedIndex
                                    )
                                    .id(index)
                                    .onTapGesture {
                                        selectedIndex = index
                                        openSelected()
                                    }
                                }
                            }
                            .padding(.vertical, 4)
                        }
                        .frame(maxHeight: 300)
                        .onChange(of: selectedIndex) { newIndex in
                            withAnimation {
                                proxy.scrollTo(newIndex, anchor: .center)
                            }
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
            .shadow(color: .black.opacity(0.3), radius: 20, y: 10)
            .frame(width: 500)
            .padding(.top, 60)
            .frame(maxHeight: .infinity, alignment: .top)
            .contentShape(Rectangle())
            .onTapGesture { /* absorb taps so they don't reach the dismiss overlay */ }
        }
        .onAppear {
            selectedIndex = 0
            // Slight delay so the view is fully in the responder chain before focusing
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                isSearchFocused = true
            }
        }
        .onChange(of: query) { _ in
            selectedIndex = 0
        }
        .onExitCommand {
            dismiss()
        }
        .background(KeyEventHandlingView(
            onUpArrow: {
                if selectedIndex > 0 {
                    selectedIndex -= 1
                }
            },
            onDownArrow: {
                if selectedIndex < filteredFiles.count - 1 {
                    selectedIndex += 1
                }
            }
        ))
    }

    private func openSelected() {
        guard !filteredFiles.isEmpty, selectedIndex < filteredFiles.count else { return }
        let file = filteredFiles[selectedIndex].file
        if appState.hasUnsavedChanges && appState.viewMode != .preview {
            appState.selectFileWithUnsavedCheck(file.url)
        } else {
            appState.selectFile(file.url)
        }
        dismiss()
    }

    private func dismiss() {
        appState.showCommandPalette = false
    }
}

// MARK: - Command Palette Row

struct CommandPaletteRow: View {
    let fileName: String
    let relativePath: String
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "doc.text")
                .font(.system(size: 13))
                .foregroundStyle(.blue)
                .frame(width: 20)
            VStack(alignment: .leading, spacing: 2) {
                Text(fileName)
                    .font(.body)
                    .lineLimit(1)
                Text(relativePath)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(isSelected ? Color.accentColor.opacity(0.15) : .clear)
        .contentShape(Rectangle())
    }
}

// MARK: - Key Event Handling (Up/Down arrows)

struct KeyEventHandlingView: NSViewRepresentable {
    let onUpArrow: () -> Void
    let onDownArrow: () -> Void

    func makeNSView(context: Context) -> KeyEventNSView {
        let view = KeyEventNSView()
        view.onUpArrow = onUpArrow
        view.onDownArrow = onDownArrow
        return view
    }

    func updateNSView(_ nsView: KeyEventNSView, context: Context) {
        nsView.onUpArrow = onUpArrow
        nsView.onDownArrow = onDownArrow
    }

    class KeyEventNSView: NSView {
        var onUpArrow: (() -> Void)?
        var onDownArrow: (() -> Void)?

        override var acceptsFirstResponder: Bool { true }

        override func keyDown(with event: NSEvent) {
            switch event.keyCode {
            case 126: // Up arrow
                onUpArrow?()
            case 125: // Down arrow
                onDownArrow?()
            default:
                super.keyDown(with: event)
            }
        }
    }
}
