import SwiftUI

// MARK: - Tab Bar View

struct TabBarView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        if !appState.tabs.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 0) {
                    ForEach(appState.tabs) { tab in
                        TabItemView(tab: tab, isActive: tab.id == appState.activeTabID)
                    }
                }
            }
            .frame(height: 32)
            .background(Color(.windowBackgroundColor))
            .overlay(Divider(), alignment: .bottom)
        }
    }
}

// MARK: - Tab Item View

struct TabItemView: View {
    @EnvironmentObject var appState: AppState
    @ObservedObject var tab: TabState
    let isActive: Bool
    @State private var isHovered = false

    var body: some View {
        Button {
            appState.selectTab(tab)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "doc.text")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)

                Text(tab.fileURL.deletingPathExtension().lastPathComponent)
                    .font(.system(size: 12))
                    .lineLimit(1)

                Text("." + tab.fileURL.pathExtension)
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)

                // Close button: visible on hover or when active
                Image(systemName: "xmark")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 14, height: 14)
                    .background(isHovered ? Color.primary.opacity(0.08) : .clear)
                    .clipShape(Circle())
                    .opacity(isHovered || isActive ? 1 : 0)
                    .onTapGesture {
                        appState.closeTab(tab)
                    }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .frame(height: 32)
            .background(isActive ? Color(.controlBackgroundColor) : Color.clear)
            .overlay(
                Rectangle()
                    .fill(isActive ? Color.accentColor : .clear)
                    .frame(height: 2),
                alignment: .bottom
            )
            .overlay(
                Rectangle()
                    .fill(Color.primary.opacity(0.08))
                    .frame(width: 1),
                alignment: .trailing
            )
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .contextMenu {
            Button("Close") {
                appState.closeTab(tab)
            }
            Button("Close Others") {
                appState.closeOtherTabs(tab)
            }
            .disabled(appState.tabs.count <= 1)
            Button("Close All") {
                appState.closeAllTabs()
            }
        }
        .help(tab.fileURL.path)
    }
}
