// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation
import Combine

/// Owns the open tabs and the active selection. Pure tab-array logic — no file
/// IO beyond constructing a TabState (via the injected FileSystemClient), and
/// no workspace/standalone-file cleanup (that stays in the coordinator).
@MainActor
final class TabStore: ObservableObject {
    @Published var tabs: [TabState] = []
    @Published var activeTabID: UUID?

    private var tabObservers: [UUID: AnyCancellable] = [:]
    private let fs: FileSystemClient

    init(fs: FileSystemClient) {
        self.fs = fs
    }

    var activeTab: TabState? {
        guard let id = activeTabID else { return nil }
        return tabs.first { $0.id == id }
    }

    /// Open `url` in a tab. If a tab already exists for it, select that one.
    func openInTab(_ url: URL) {
        if let existing = tabs.first(where: { $0.fileURL == url }) {
            activeTabID = existing.id
            objectWillChange.send()
            return
        }
        let tab = TabState(fileURL: url, fs: fs)
        tabs.append(tab)
        activeTabID = tab.id
        observeTab(tab)
    }

    /// Remove a tab and select an adjacent one. Does not touch workspace state.
    func closeTab(_ tab: TabState) {
        guard let index = tabs.firstIndex(where: { $0.id == tab.id }) else { return }
        tabObservers.removeValue(forKey: tab.id)
        tabs.remove(at: index)

        if activeTabID == tab.id {
            if tabs.isEmpty {
                activeTabID = nil
            } else if index < tabs.count {
                activeTabID = tabs[index].id
            } else {
                activeTabID = tabs[tabs.count - 1].id
            }
        }
    }

    func closeOtherTabs(_ tab: TabState) {
        for t in tabs where t.id != tab.id {
            tabObservers.removeValue(forKey: t.id)
        }
        tabs = [tab]
        activeTabID = tab.id
    }

    func closeAllTabs() {
        tabObservers.removeAll()
        tabs.removeAll()
        activeTabID = nil
    }

    func selectTab(_ tab: TabState) {
        activeTabID = tab.id
        objectWillChange.send()
    }

    func selectNextTab() {
        guard tabs.count > 1, let currentID = activeTabID,
              let index = tabs.firstIndex(where: { $0.id == currentID }) else { return }
        activeTabID = tabs[(index + 1) % tabs.count].id
        objectWillChange.send()
    }

    func selectPreviousTab() {
        guard tabs.count > 1, let currentID = activeTabID,
              let index = tabs.firstIndex(where: { $0.id == currentID }) else { return }
        activeTabID = tabs[(index - 1 + tabs.count) % tabs.count].id
        objectWillChange.send()
    }

    private func observeTab(_ tab: TabState) {
        tabObservers[tab.id] = tab.objectWillChange.sink { [weak self] _ in
            self?.objectWillChange.send()
        }
    }
}
