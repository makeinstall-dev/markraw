// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI

// MARK: - Activity Bar

struct ActivityBarView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        VStack(spacing: 0) {
            ForEach(SidebarPanel.allCases, id: \.self) { panel in
                ActivityBarButton(
                    panel: panel,
                    isActive: appState.activeSidebarPanel == panel && appState.isSidebarVisible
                ) {
                    if appState.activeSidebarPanel == panel {
                        appState.isSidebarVisible.toggle()
                    } else {
                        appState.activeSidebarPanel = panel
                        appState.isSidebarVisible = true
                    }
                }
            }

            Spacer()
        }
        .frame(width: 44)
        .background(Color(.windowBackgroundColor))
    }
}

// MARK: - Activity Bar Button

struct ActivityBarButton: View {
    let panel: SidebarPanel
    let isActive: Bool
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: panel.icon)
                .font(.system(size: 16))
                .foregroundStyle(isActive ? Color.accentColor : .secondary)
                .frame(width: 44, height: 44)
                .background(isHovered ? Color.primary.opacity(0.06) : .clear)
                .overlay(
                    Rectangle()
                        .fill(isActive ? Color.accentColor : .clear)
                        .frame(width: 2),
                    alignment: .leading
                )
        }
        .buttonStyle(.plain)
        .help(panel.label)
        .onHover { isHovered = $0 }
    }
}
