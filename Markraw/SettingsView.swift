// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI
import AppKit

struct SettingsView: View {
    /// Kept here, above the themed content, so a theme change (which rebuilds
    /// that content) doesn't switch tabs.
    @State private var selectedTab = 0

    var body: some View {
        // A stable container: its onAppear runs when the window opens, not when
        // the themed content inside is rebuilt.
        VStack(spacing: 0) {
            tabs.themedWindowContent()
        }
        .onAppear {
            selectedTab = 0
        }
    }

    private var tabs: some View {
        TabView(selection: $selectedTab) {
            AppearanceTab()
                .tabItem { Label("Appearance", systemImage: "paintbrush") }
                .tag(0)

            ContentTab()
                .tabItem { Label("Content", systemImage: "doc.text") }
                .tag(1)

            GeneralTab()
                .tabItem { Label("General", systemImage: "gearshape") }
                .tag(2)
        }
        .frame(width: 540, height: 510)
    }
}

// MARK: - Appearance Tab

struct AppearanceTab: View {
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.auto.rawValue
    @AppStorage("markdownTheme") private var markdownThemeRaw: String = MarkdownTheme.auto.rawValue
    @AppStorage("exportTheme") private var exportThemeRaw: String = ExportTheme.matchSelected.rawValue

    private var appTheme: AppTheme { AppTheme(rawValue: appThemeRaw) ?? .auto }

    private var selectedAppTheme: Binding<AppTheme> {
        Binding(
            get: { AppTheme(rawValue: appThemeRaw) ?? .auto },
            set: { appThemeRaw = $0.rawValue }
        )
    }

    private var selectedMarkdownTheme: Binding<MarkdownTheme> {
        Binding(
            get: { MarkdownTheme(rawValue: markdownThemeRaw) ?? .auto },
            set: { markdownThemeRaw = $0.rawValue }
        )
    }

    private var selectedExportTheme: Binding<ExportTheme> {
        Binding(
            get: { ExportTheme(rawValue: exportThemeRaw) ?? .matchSelected },
            set: { exportThemeRaw = $0.rawValue }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 10) {
                Label("App Theme", systemImage: "paintbrush")
                    .font(.headline)

                HStack(spacing: 12) {
                    ForEach(AppTheme.allCases) { theme in
                        ThemeCard(
                            title: theme.label,
                            icon: iconFor(theme),
                            isSelected: appTheme == theme
                        ) {
                            selectedAppTheme.wrappedValue = theme
                        }
                        .accessibilityIdentifier("app-theme-\(theme.rawValue)")
                    }
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 10) {
                Label("Export Theme", systemImage: "arrow.up.doc")
                    .font(.headline)

                Picker("Export Theme", selection: selectedExportTheme) {
                    ForEach(ExportTheme.allCases) { theme in
                        Text(theme.label).tag(theme)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .frame(maxWidth: 260, alignment: .leading)

                Text("Theme used when exporting to HTML. “Match selected theme” follows your current Markdown theme. PDF export has its own theme, chosen when you export.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Divider()

            VStack(alignment: .leading, spacing: 10) {
                Label("Markdown Theme", systemImage: "doc.richtext")
                    .font(.headline)

                ScrollView {
                    LazyVGrid(columns: [
                        GridItem(.flexible()),
                        GridItem(.flexible()),
                        GridItem(.flexible()),
                        GridItem(.flexible())
                    ], spacing: 8) {
                        ForEach(MarkdownTheme.allCases) { theme in
                            MarkdownThemeCard(
                                theme: theme,
                                isSelected: (MarkdownTheme(rawValue: markdownThemeRaw) ?? .auto) == theme
                            ) {
                                selectedMarkdownTheme.wrappedValue = theme
                            }
                        }
                    }
                }
            }
        }
        .padding(24)
    }

    private func iconFor(_ theme: AppTheme) -> String {
        switch theme {
        case .auto: return "circle.lefthalf.filled"
        case .light: return "sun.max.fill"
        case .dark: return "moon.fill"
        }
    }
}

// MARK: - Content Tab

struct ContentTab: View {
    @AppStorage("contentMaxWidth") private var contentMaxWidth: Double = 980
    @AppStorage("imageMaxWidth") private var imageMaxWidth: Double = 100
    @AppStorage("editorFontSize") private var editorFontSize: Double = SettingsStore.defaultEditorFontSize
    @AppStorage("previewFontSize") private var previewFontSize: Double = SettingsStore.defaultPreviewFontSize
    @AppStorage(SettingsStore.showFrontMatterKey) private var showFrontMatter = true

    var body: some View {
        ScrollView {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 10) {
                Label("Font Size", systemImage: "textformat.size")
                    .font(.headline)

                HStack {
                    Text("Editor")
                    Spacer()
                    Text("\(Int(editorFontSize))pt")
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                Slider(value: $editorFontSize,
                       in: AppState.editorFontRange.lowerBound...AppState.editorFontRange.upperBound,
                       step: 1) {}
                    .controlSize(.small)

                HStack {
                    Text("Preview")
                    Spacer()
                    Text("\(Int(previewFontSize))pt")
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                Slider(value: $previewFontSize,
                       in: AppState.previewFontRange.lowerBound...AppState.previewFontRange.upperBound,
                       step: 1) {}
                    .controlSize(.small)

                HStack {
                    Text("⌘ + / ⌘ − / ⌘ 0").font(.caption2).foregroundStyle(.tertiary)
                    Spacer()
                    Button("Reset") {
                        editorFontSize = SettingsStore.defaultEditorFontSize
                        previewFontSize = SettingsStore.defaultPreviewFontSize
                    }.font(.caption).buttonStyle(.link)
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 10) {
                Label("Content Width", systemImage: "arrow.left.and.right")
                    .font(.headline)

                HStack {
                    Text("Max width")
                    Spacer()
                    if contentMaxWidth == 0 {
                        Text("Full width")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("\(Int(contentMaxWidth))px")
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                }
                Slider(value: $contentMaxWidth, in: 0...1400, step: 20) {}
                    .controlSize(.small)
                HStack {
                    Text("Full").font(.caption2).foregroundStyle(.tertiary)
                    Spacer()
                    Button("Reset") { contentMaxWidth = 980 }.font(.caption).buttonStyle(.link)
                    Spacer()
                    Text("1400px").font(.caption2).foregroundStyle(.tertiary)
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Image max width")
                    Spacer()
                    Text("\(Int(imageMaxWidth))%")
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                Slider(value: $imageMaxWidth, in: 10...100, step: 5) {}
                    .controlSize(.small)
                HStack {
                    Text("10%").font(.caption2).foregroundStyle(.tertiary)
                    Spacer()
                    Button("Reset") { imageMaxWidth = 100 }.font(.caption).buttonStyle(.link)
                    Spacer()
                    Text("100%").font(.caption2).foregroundStyle(.tertiary)
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 10) {
                Label("Front Matter", systemImage: "tablecells")
                    .font(.headline)

                Toggle("Show front matter above the document", isOn: $showFrontMatter)

                Text("Front matter is the block of details, such as a title or tags, between two --- lines at the top of a file. When this is on, Markraw shows it as a table in the preview and in PDF and HTML exports.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(24)
        }
    }
}

// MARK: - General Tab

struct GeneralTab: View {
    @AppStorage("excludedFolders") private var excludedFolders: String = AppState.defaultExcludedFolders
    @AppStorage("appLanguageOverride") private var languageRaw: String = AppLanguage.system.rawValue
    // Default must match SettingsStore.reopenWindowsAtLaunch.
    @AppStorage(SettingsStore.reopenWindowsAtLaunchKey) private var reopenWindowsAtLaunch = true
    @State private var cliToggle = false
    @State private var showRestartAlert = false
    @ObservedObject private var updates = UpdateService.shared

    private var languageBinding: Binding<AppLanguage> {
        Binding(
            get: { AppLanguage(rawValue: languageRaw) ?? .system },
            set: { newValue in
                guard newValue.rawValue != languageRaw else { return }
                languageRaw = newValue.rawValue
                newValue.apply()
                showRestartAlert = true
            }
        )
    }

    var body: some View {
        ScrollView {
        VStack(alignment: .leading, spacing: 20) {
            // Language
            VStack(alignment: .leading, spacing: 10) {
                Label("Language", systemImage: "globe")
                    .font(.headline)

                Picker("Language", selection: languageBinding) {
                    ForEach(AppLanguage.allCases) { language in
                        Text(language.displayName).tag(language)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .frame(maxWidth: 260, alignment: .leading)

                Text("Markraw follows your system language by default. Changing this takes effect after you restart the app.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Divider()

            // Startup
            VStack(alignment: .leading, spacing: 10) {
                Label("Startup", systemImage: "macwindow.on.rectangle")
                    .font(.headline)

                Toggle("Reopen windows and documents at launch", isOn: $reopenWindowsAtLaunch)

                Text("Markraw reopens the windows, folders, and tabs that were open when you quit. Items that no longer exist are skipped.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Divider()

            // Updates (only in builds that can update themselves)
            if updates.isEnabled {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label("Updates", systemImage: "arrow.triangle.2.circlepath")
                            .font(.headline)
                        Spacer()
                        Button("Check Now") { updates.checkForUpdates() }
                            .font(.caption)
                            .buttonStyle(.link)
                            .disabled(!updates.canCheckForUpdates)
                    }

                    Toggle("Automatically check for updates", isOn: Binding(
                        get: { updates.automaticallyChecksForUpdates },
                        set: { updates.automaticallyChecksForUpdates = $0 }
                    ))

                    Text("Markraw checks for a new version once a day and asks before installing it.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Divider()
            }

            // Ignored Folders
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("Ignored Folders", systemImage: "folder.badge.minus")
                        .font(.headline)
                    Spacer()
                    Button("Reset") { excludedFolders = AppState.defaultExcludedFolders }
                        .font(.caption)
                        .buttonStyle(.link)
                }

                Text("Folders with these names are skipped when scanning.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                ExcludedFoldersView(raw: $excludedFolders)
            }

            Divider()

            // Command Line Tool
            VStack(alignment: .leading, spacing: 10) {
                Label("Command Line Tool", systemImage: "terminal")
                    .font(.headline)

                let _ = cliToggle
                if CLIInstaller.isInstalled {
                    HStack(spacing: 0) {
                        HStack(spacing: 10) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.title2)
                                .foregroundStyle(.green)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("`markraw` is installed")
                                    .font(.body)
                                    .fontWeight(.medium)
                                Text(CLIInstaller.installPath)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        Button {
                            CLIInstaller.uninstall()
                            cliToggle.toggle()
                        } label: {
                            Text("Uninstall")
                                .font(.caption)
                                .foregroundStyle(.red)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(12)
                    .background(Color(.controlBackgroundColor))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                    )
                } else {
                    VStack(spacing: 12) {
                        HStack(spacing: 10) {
                            Image(systemName: "terminal")
                                .font(.title2)
                                .foregroundStyle(.secondary)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Open files from the terminal")
                                    .font(.body)
                                Text("markraw README.md  ·  markraw docs/")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .fontDesign(.monospaced)
                            }
                            Spacer()
                        }

                        Button {
                            CLIInstaller.install()
                            cliToggle.toggle()
                        } label: {
                            HStack {
                                Image(systemName: "arrow.down.circle")
                                Text("Install `markraw` Command")
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                    }
                    .padding(12)
                    .background(Color(.controlBackgroundColor))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                    )
                }
            }
        }
        .padding(24)
        }
        .alert("Restart Required", isPresented: $showRestartAlert) {
            Button("Restart Now") { Self.relaunch() }
            Button("Later", role: .cancel) {}
        } message: {
            Text("Markraw needs to restart to finish changing the language.")
        }
    }

    /// Relaunch the app so the new `AppleLanguages` value is picked up at launch.
    private static func relaunch() {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration) { _, _ in
            DispatchQueue.main.async { NSApp.terminate(nil) }
        }
    }
}

// MARK: - App Theme Card

struct ThemeCard: View {
    let title: String
    let icon: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.title2)
                    .frame(height: 24)
                Text(title)
                    .font(.caption)
                    .fontWeight(.medium)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(isSelected ? Color.accentColor.opacity(0.15) : Color(.controlBackgroundColor))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(isSelected ? Color.accentColor : Color.primary.opacity(0.12), lineWidth: isSelected ? 2 : 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Markdown Theme Card

struct MarkdownThemeCard: View {
    let theme: MarkdownTheme
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 0) {
                themePreview
                    .frame(height: 40)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous).path(in: CGRect(x: 0, y: 0, width: 200, height: 40)))

                Text(theme.label)
                    .font(.caption2)
                    .fontWeight(.medium)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity)
            }
            .background(Color(.controlBackgroundColor))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(isSelected ? Color.accentColor : Color.primary.opacity(0.1), lineWidth: isSelected ? 2 : 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var themePreview: some View {
        let colors = theme == .auto ? MarkdownTheme.githubLight.colors : theme.colors
        ZStack(alignment: .leading) {
            Color(hex: colors.background)
            VStack(alignment: .leading, spacing: 3) {
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(Color(hex: colors.foreground).opacity(0.7))
                    .frame(width: 50, height: 4)
                RoundedRectangle(cornerRadius: 1)
                    .fill(Color(hex: colors.foreground).opacity(0.3))
                    .frame(width: 70, height: 3)
                RoundedRectangle(cornerRadius: 1)
                    .fill(Color(hex: colors.codeBg == colors.background ? colors.foreground : colors.codeBg))
                    .opacity(colors.codeBg == colors.background ? 0.15 : 1)
                    .frame(width: 55, height: 8)
                RoundedRectangle(cornerRadius: 1)
                    .fill(Color(hex: colors.foreground).opacity(0.3))
                    .frame(width: 45, height: 3)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
        }
    }
}

// MARK: - Excluded Folders (chip view)

struct ExcludedFoldersView: View {
    @Binding var raw: String
    @State private var newFolder = ""

    private var folders: [String] {
        raw.split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    private func remove(_ folder: String) {
        var list = folders
        list.removeAll { $0 == folder }
        raw = list.joined(separator: ", ")
    }

    private func add() {
        let trimmed = newFolder.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, !folders.contains(trimmed) else { return }
        if raw.trimmingCharacters(in: .whitespaces).isEmpty {
            raw = trimmed
        } else {
            raw += ", \(trimmed)"
        }
        newFolder = ""
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            FlowLayout(spacing: 6) {
                ForEach(folders, id: \.self) { folder in
                    HStack(spacing: 4) {
                        Text(folder)
                            .font(.system(.caption, design: .monospaced))
                        Button {
                            remove(folder)
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color(.controlBackgroundColor))
                    .clipShape(Capsule())
                    .overlay(
                        Capsule().strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
                    )
                }
            }

            HStack(spacing: 6) {
                TextField("Add folder name...", text: $newFolder)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(.caption, design: .monospaced))
                    .onSubmit { add() }
                Button(action: add) {
                    Image(systemName: "plus.circle.fill")
                }
                .buttonStyle(.plain)
                .disabled(newFolder.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }
}

// MARK: - Flow Layout (wrapping horizontal layout)

struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = computeRows(proposal: proposal, subviews: subviews)
        var height: CGFloat = 0
        for (i, row) in rows.enumerated() {
            let rowHeight = row.map { $0.sizeThatFits(.unspecified).height }.max() ?? 0
            height += rowHeight + (i > 0 ? spacing : 0)
        }
        return CGSize(width: proposal.width ?? 0, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = computeRows(proposal: proposal, subviews: subviews)
        var y = bounds.minY
        for row in rows {
            let rowHeight = row.map { $0.sizeThatFits(.unspecified).height }.max() ?? 0
            var x = bounds.minX
            for subview in row {
                let size = subview.sizeThatFits(.unspecified)
                subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += rowHeight + spacing
        }
    }

    private func computeRows(proposal: ProposedViewSize, subviews: Subviews) -> [[LayoutSubviews.Element]] {
        let maxWidth = proposal.width ?? .infinity
        var rows: [[LayoutSubviews.Element]] = [[]]
        var currentWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentWidth + size.width > maxWidth && !rows[rows.count - 1].isEmpty {
                rows.append([])
                currentWidth = 0
            }
            rows[rows.count - 1].append(subview)
            currentWidth += size.width + spacing
        }
        return rows
    }
}

// MARK: - Hex Color Helper

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255.0
        let g = Double((int >> 8) & 0xFF) / 255.0
        let b = Double(int & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}
