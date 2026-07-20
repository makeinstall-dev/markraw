// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI

// MARK: - Browser View (activity bar + sidebar + detail)

struct BrowserView: View {
    @EnvironmentObject var appState: AppState
    let themeColors: ThemeColors
    @State private var searchInFileQuery = ""
    @AppStorage("showTOC") private var showTOC = true
    @State private var sidebarWidth: CGFloat = 260

    var body: some View {
        HStack(spacing: 0) {
            ActivityBarView()

            if appState.isSidebarVisible {
                Divider()

                sidebarContent
                    .frame(width: sidebarWidth)
                    .transition(.move(edge: .leading).combined(with: .opacity))

                DraggableDivider(width: $sidebarWidth, minWidth: 200, maxWidth: 400)
            }

            Divider()

            VStack(spacing: 0) {
                TabBarView()
                    .zIndex(1)

                detailContent
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .overlay {
            if appState.showCommandPalette {
                QuickOpenView()
            }
        }
        // Invisible ⌘= alias for "Increase Font Size" so both ⌘+ and ⌘= zoom
        // in (browser/Preview convention). A menu item allows only one key
        // equivalent, so the alias lives here as a hidden shortcut.
        .background {
            Button("") { appState.increaseActiveFontSize() }
                .keyboardShortcut("=", modifiers: [.command])
                .disabled(appState.activeTab == nil)
                .opacity(0)
                .accessibilityHidden(true)
        }
        .animation(.easeInOut(duration: 0.2), value: appState.isSidebarVisible)
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                Button { appState.goBack() } label: {
                    Image(systemName: "chevron.left")
                }
                .disabled(!appState.canGoBack)
                .help("Back (⌘ [)")

                Button { appState.goForward() } label: {
                    Image(systemName: "chevron.right")
                }
                .disabled(!appState.canGoForward)
                .help("Forward (⌘ ])")

                Button { appState.refreshCurrentFile() } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .disabled(appState.activeTab == nil)
                .help("Refresh (⌘ R)")
            }

            ToolbarItemGroup(placement: .automatic) {
                Picker("View Mode", selection: $appState.viewMode) {
                    ForEach(ViewMode.allCases, id: \.self) { mode in
                        Label(mode.label, systemImage: mode.icon)
                            .tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .disabled(appState.activeTab == nil)
                .help("Switch view mode (⌘ E)")
                .padding(.horizontal, 4)
            }

            ToolbarItem(placement: .automatic) {
                HStack(spacing: 6) {
                    Button {
                        appState.saveCurrentFile()
                    } label: {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: "square.and.arrow.down")
                            if appState.hasUnsavedChanges {
                                Circle()
                                    .fill(Color.orange)
                                    .frame(width: 6, height: 6)
                                    .offset(x: 3, y: -3)
                            }
                        }
                    }
                    .disabled(!appState.hasUnsavedChanges)
                    .help("Save (⌘ S)")

                    Button { showTOC.toggle() } label: {
                        Image(systemName: "list.bullet.indent")
                    }
                    .disabled(appState.activeTab == nil)
                    .help("Toggle Table of Contents (⌘ ⇧ T)")


                    SearchInFileField(query: $searchInFileQuery)
                        .disabled(appState.activeTab == nil)
                        .help("Search in file")
                }
                .padding(.horizontal, 6)
            }
        }
    }

    @ViewBuilder
    private var sidebarContent: some View {
        switch appState.activeSidebarPanel {
        case .explorer:
            SidebarView()
        case .search:
            GlobalSearchView()
        case .favorites:
            FavoritesPanelView()
        }
    }

    @ViewBuilder
    private var detailContent: some View {
        if appState.selectedFileURL != nil {
            VStack(spacing: 0) {
                // Unsaved changes — no banner, handled in toolbar

                if let tab = appState.activeTab, tab.hasExternalChange {
                    ExternalChangeBanner(tab: tab)
                }

                HStack(spacing: 0) {
                    switch appState.viewMode {
                    case .preview:
                        MarkdownPreviewView(themeColors: themeColors, searchQuery: searchInFileQuery)

                    case .edit:
                        editView

                    case .split:
                        editView

                        Divider()

                        MarkdownPreviewView(themeColors: themeColors, searchQuery: searchInFileQuery)
                    }

                    if showTOC && !appState.tableOfContents.isEmpty && appState.viewMode != .edit {
                        Divider()
                        TOCView()
                            .frame(minWidth: 180, idealWidth: 250, maxWidth: 350)
                            .transition(.move(edge: .trailing).combined(with: .opacity))
                    }
                }
                .animation(.easeInOut(duration: 0.2), value: showTOC)
                .animation(.easeInOut(duration: 0.2), value: appState.tableOfContents.isEmpty)
            }
            .alert("Unsaved Changes", isPresented: $appState.showCloseTabAlert) {
                Button("Save and Close", role: nil) {
                    appState.saveCurrentFile()
                    if let tab = appState.pendingCloseTab {
                        appState.pendingCloseTab = nil
                        appState.closeTab(tab)
                    }
                }
                Button("Discard", role: .destructive) {
                    // Reset content to disk version so hasUnsavedChanges becomes false
                    if let tab = appState.activeTab {
                        tab.content = tab.contentOnDisk
                    }
                    if let tab = appState.pendingCloseTab {
                        appState.pendingCloseTab = nil
                        appState.closeTab(tab)
                    }
                }
                Button("Cancel", role: .cancel) {
                    appState.pendingCloseTab = nil
                }
            } message: {
                Text("This file has unsaved changes. Do you want to save before closing?")
            }
            .alert("Unsaved Changes", isPresented: $appState.showRenameAlert) {
                Button("Save and Rename") {
                    appState.completeRenameForActiveFile(saveFirst: true)
                }
                Button("Discard and Rename", role: .destructive) {
                    appState.completeRenameForActiveFile(saveFirst: false)
                }
                Button("Cancel", role: .cancel) {
                    appState.cancelPendingRename()
                }
            } message: {
                Text("This file has unsaved changes. What would you like to do before renaming?")
            }
            .alert(appState.pendingDeleteFileTitle, isPresented: $appState.showDeleteFileAlert) {
                Button("Delete", role: .destructive) {
                    appState.confirmDeleteFile()
                }
                Button("Cancel", role: .cancel) {
                    appState.cancelDeleteFile()
                }
            } message: {
                Text("This file will be permanently deleted and cannot be recovered.")
            }
            .alert(appState.pendingDeleteFolderTitle, isPresented: $appState.showDeleteFolderAlert) {
                Button("Delete", role: .destructive) {
                    appState.confirmDeleteFolder()
                }
                Button("Cancel", role: .cancel) {
                    appState.cancelDeleteFolder()
                }
            } message: {
                Text("This folder and all its contents will be permanently deleted.")
            }
        } else {
            GeometryReader { geo in
                WelcomeView()
                    .frame(width: geo.size.width, height: geo.size.height)
            }
        }
    }

    @ViewBuilder
    private var editView: some View {
        MarkdownEditorView(
            text: Binding(
                get: { appState.selectedContent },
                set: { newValue in
                    appState.selectedContent = newValue
                    appState.checkUnsavedChanges()
                    appState.tableOfContents = TOCItem.extract(from: newValue)
                }
            ),
            searchQuery: searchInFileQuery
        )
    }
}

// MARK: - External Change Banner

/// Shown when the active tab's file changed on disk while it had unsaved edits.
/// Lets the user reload the disk version (discarding edits) or keep their edits.
struct ExternalChangeBanner: View {
    @ObservedObject var tab: TabState

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundColor(.orange)

            Text("This file changed on disk while you had unsaved edits.")
                .font(.callout)

            Spacer()

            Button("Reload") {
                tab.reloadFromDisk()
            }
            .help("Discard your edits and load the version on disk")

            Button("Keep My Version") {
                tab.keepLocalVersion()
            }
            .help("Keep your edits; saving will overwrite the version on disk")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.orange.opacity(0.12))
        .overlay(alignment: .bottom) { Divider() }
        .transition(.move(edge: .top).combined(with: .opacity))
    }
}

// MARK: - Draggable Divider for sidebar resize

struct DraggableDivider: View {
    @Binding var width: CGFloat
    let minWidth: CGFloat
    let maxWidth: CGFloat
    @State private var dragStartWidth: CGFloat?

    var body: some View {
        Rectangle()
            .fill(Color(.separatorColor).opacity(0.01))
            .frame(width: 3)
            .contentShape(Rectangle())
            .onHover { hovering in
                if hovering {
                    NSCursor.resizeLeftRight.push()
                } else {
                    NSCursor.pop()
                }
            }
            .gesture(
                DragGesture(minimumDistance: 1)
                    .onChanged { value in
                        if dragStartWidth == nil { dragStartWidth = width }
                        let newWidth = (dragStartWidth ?? width) + value.translation.width
                        width = min(max(newWidth, minWidth), maxWidth)
                    }
                    .onEnded { _ in
                        dragStartWidth = nil
                    }
            )
    }
}
