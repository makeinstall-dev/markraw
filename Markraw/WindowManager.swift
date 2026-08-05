// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI
import AppKit

// MARK: - Window Manager

/// App-level registry of open windows and their per-window ``AppState``.
///
/// Each window owns its own `AppState` (independent workspace), so the
/// `AppDelegate` and global handlers (file-open events, ⌘W, the quit guard) need
/// a way to find the right window's state. Windows register on appear and report
/// when they become key; `activeState` is the front window — the target for
/// newly opened files. File-open events that arrive before any window exists are
/// queued and flushed to the first window that registers.
@MainActor
final class WindowManager: ObservableObject {
    static let shared = WindowManager()

    /// All currently-open windows' states, in registration order. Strong refs:
    /// a window's state is released when the window closes (`unregister`).
    private(set) var states: [AppState] = []

    /// The most-recently-key window's state — where externally opened files go.
    weak var activeState: AppState?

    private var pendingURLs: [URL] = []

    func register(_ state: AppState) {
        if !states.contains(where: { $0 === state }) { states.append(state) }
        activeState = state
        flushPending(to: state)
    }

    func unregister(_ state: AppState) {
        states.removeAll { $0 === state }
        if activeState === state { activeState = states.last }
    }

    func setActive(_ state: AppState) {
        activeState = state
    }

    /// Open `url` in the front window (as a new tab), or queue it until a window
    /// exists.
    func open(_ url: URL) {
        if let state = activeState {
            state.handleOpen(url: url)
        } else {
            pendingURLs.append(url)
        }
    }

    private func flushPending(to state: AppState) {
        guard !pendingURLs.isEmpty else { return }
        let urls = pendingURLs
        pendingURLs.removeAll()
        for url in urls { state.handleOpen(url: url) }
    }
}

// MARK: - Key-window observer

/// Invisible helper that finds its hosting `NSWindow` and reports when that
/// window becomes key, so the ``WindowManager`` can track the active window.
struct WindowActivationObserver: NSViewRepresentable {
    let onActivate: () -> Void

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { context.coordinator.attach(to: view.window) }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async { context.coordinator.attach(to: nsView.window) }
    }

    func makeCoordinator() -> Coordinator { Coordinator(onActivate: onActivate) }

    final class Coordinator {
        private let onActivate: () -> Void
        private weak var window: NSWindow?
        private var observer: NSObjectProtocol?

        init(onActivate: @escaping () -> Void) { self.onActivate = onActivate }

        func attach(to window: NSWindow?) {
            guard let window, window !== self.window else { return }
            self.window = window
            if let observer { NotificationCenter.default.removeObserver(observer) }
            observer = NotificationCenter.default.addObserver(
                forName: NSWindow.didBecomeKeyNotification,
                object: window,
                queue: .main
            ) { [weak self] _ in self?.onActivate() }
            if window.isKeyWindow { onActivate() }
        }

        deinit {
            if let observer { NotificationCenter.default.removeObserver(observer) }
        }
    }
}
