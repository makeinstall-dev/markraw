import SwiftUI
import UniformTypeIdentifiers

// MARK: - Main View

struct MainView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        Group {
            if appState.hasSidebarContent {
                BrowserView()
            } else {
                WelcomeView()
            }
        }
        .preferredColorScheme(appState.darkMode ? .dark : .light)
        .frame(minWidth: 600, minHeight: 450)
        .onDrop(of: [.fileURL], isTargeted: nil) { providers in
            handleDrop(providers)
            return true
        }
    }

    private func handleDrop(_ providers: [NSItemProvider]) {
        for provider in providers {
            provider.loadObject(ofClass: NSURL.self) { reading, _ in
                guard let url = reading as? URL else { return }
                DispatchQueue.main.async {
                    appState.handleOpen(url: url)
                }
            }
        }
    }
}

// MARK: - Welcome View

struct WelcomeView: View {
    @EnvironmentObject var appState: AppState
    @State private var isDropTargeted = false

    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "doc.richtext")
                .font(.system(size: 64))
                .foregroundStyle(.tertiary)

            Text("Markdown Viewer")
                .font(.largeTitle)
                .fontWeight(.semibold)

            Text("Open a Markdown file or folder to get started,\nor drag and drop here.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)

            HStack(spacing: 16) {
                Button("Open File...") { appState.openFilePanel() }
                Button("Open Folder...") { appState.openFolderPanel() }
            }
            .controlSize(.large)

            Text("Tip: `open -a \"Markdown Viewer\" /path` from the terminal")
                .font(.caption)
                .foregroundStyle(.quaternary)
        }
        .padding(40)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [8]))
                .foregroundStyle(isDropTargeted ? .blue : .clear)
                .padding(16)
        )
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            for provider in providers {
                provider.loadObject(ofClass: NSURL.self) { reading, _ in
                    guard let url = reading as? URL else { return }
                    DispatchQueue.main.async { appState.handleOpen(url: url) }
                }
            }
            return true
        }
    }
}

// MARK: - Browser View (sidebar + detail)

struct BrowserView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        NavigationSplitView {
            SidebarView()
                .navigationSplitViewColumnWidth(min: 200, ideal: 260, max: 400)
        } detail: {
            if appState.selectedFileURL != nil {
                MarkdownPreviewView()
            } else {
                Text("Select a file from the sidebar")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .toolbar {
            ToolbarItem(placement: .automatic) {
                ThemeToggleButton()
            }
        }
    }
}

// MARK: - Sidebar

struct SidebarView: View {
    @EnvironmentObject var appState: AppState
    @State private var searchText = ""

    var body: some View {
        List(selection: $appState.selectedFileURL) {
            // --- Standalone files on top ---
            if !filteredStandaloneFiles.isEmpty {
                Section("Files") {
                    ForEach(filteredStandaloneFiles) { file in
                        FileRow(name: file.url.lastPathComponent, subtitle: nil)
                            .tag(file.url)
                            .contextMenu {
                                Button("Remove") { appState.removeStandaloneFile(file) }
                            }
                    }
                }
            }

            // --- Folder groups ---
            ForEach(filteredFolders) { folder in
                Section {
                    ForEach(folder.files) { file in
                        FileRow(
                            name: file.url.deletingPathExtension().lastPathComponent,
                            subtitle: file.relativePath.contains("/")
                                ? directoryPart(of: file.relativePath)
                                : nil
                        )
                        .tag(file.url)
                    }
                    .contextMenu {
                        Button("Remove Folder") { appState.removeFolder(folder) }
                    }
                } header: {
                    Label(folder.name, systemImage: "folder.fill")
                }
            }
        }
        .searchable(text: $searchText, prompt: "Filter files")
        .listStyle(.sidebar)
        .onChange(of: appState.selectedFileURL) { newURL in
            if let url = newURL {
                appState.selectFile(url)
            }
        }
    }

    // MARK: Filtering

    private var filteredStandaloneFiles: [MarkdownFileItem] {
        guard !searchText.isEmpty else { return appState.standaloneFiles }
        return appState.standaloneFiles.filter {
            $0.relativePath.localizedCaseInsensitiveContains(searchText)
        }
    }

    private var filteredFolders: [OpenFolder] {
        guard !searchText.isEmpty else { return appState.openFolders }
        return appState.openFolders.compactMap { folder in
            let filtered = folder.files.filter {
                $0.relativePath.localizedCaseInsensitiveContains(searchText)
            }
            guard !filtered.isEmpty else { return nil }
            var copy = folder
            copy.files = filtered
            return copy
        }
    }

    private func directoryPart(of path: String) -> String {
        path.split(separator: "/").dropLast().joined(separator: " / ")
    }
}

// MARK: - File Row

struct FileRow: View {
    let name: String
    let subtitle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(name)
                .font(.body)
                .lineLimit(1)
            if let subtitle {
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }
}

// MARK: - Preview

struct MarkdownPreviewView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        MarkdownWebView(
            markdown: appState.selectedContent,
            darkMode: appState.darkMode
        )
    }
}

// MARK: - Theme Toggle

struct ThemeToggleButton: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        Button {
            appState.darkMode.toggle()
        } label: {
            Image(systemName: appState.darkMode ? "sun.max.fill" : "moon.fill")
        }
        .help(appState.darkMode ? "Switch to Light Mode" : "Switch to Dark Mode")
    }
}
