// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI
import AppKit
import Combine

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
    static let shared: WindowManager = {
        // The unit tests run inside the app (as its test host), and UI tests
        // launch it: neither may restore nor overwrite the user's session.
        guard LaunchMode.persistsSession(environment: ProcessInfo.processInfo.environment) else {
            return WindowManager()
        }
        return WindowManager(session: SessionStore(), settings: SettingsStore())
    }()

    /// All currently-open windows' states, in registration order. Strong refs:
    /// a window's state is released when the window closes (`unregister`).
    private(set) var states: [AppState] = []

    /// The most-recently-key window's state — where externally opened files go.
    weak var activeState: AppState?

    private var pendingURLs: [URL] = []

    /// Session persistence. Both nil (the default, used by tests) means no
    /// session is saved or restored.
    private let session: SessionStore?
    private let settings: SettingsStore?

    init(session: SessionStore? = nil, settings: SettingsStore? = nil) {
        self.session = session
        self.settings = settings
    }

    /// - Parameter requested: the window was opened by the restore itself
    ///   (`openWindow`, the "restore" window group), as opposed to the launch
    ///   window, a system-restored one, or one the user opened.
    func register(_ state: AppState, requested: Bool = false) {
        let isNew = !states.contains(where: { $0 === state })
        if isNew {
            states.append(state)
            observe(state)
        }
        activeState = state
        // A window's view can disappear and reappear (SwiftUI does this to
        // the launch window when the app is launched to open a file), so
        // "new to the registry" isn't "new window": only a state's first
        // registration takes a saved window.
        let isFirstRegistration = !state.hasRegisteredWindow
        state.hasRegisteredWindow = true
        if !restoreStarted { beginRestore() }
        if isFirstRegistration {
            if requested, windowsRequested > 0 {
                // One of ours: it restores the next saved window — even after
                // a timeout (then from the unclaimed ones). If another window
                // took the saved window it was opened for, it's surplus:
                // close it rather than leave a blank window behind. A
                // restore-group window nobody asked for (e.g. one macOS state
                // restoration brings back after the setting was turned off)
                // isn't ours: it falls through and is kept like any window.
                windowsRequested -= 1
                guard !restoreQueue.isEmpty else { closeSurplusWindow(state); return }
                state.restore(from: restoreQueue.removeFirst())
            } else if isRestoring, !restoreQueue.isEmpty {
                // The launch window, or one macOS opened on its own.
                state.restore(from: restoreQueue.removeFirst())
            }
        }
        if isRestoring {
            if restoreQueue.isEmpty { finishRestore() } else if isFirstRegistration { requestRestoreWindow() }
        } else {
            flushPending(to: state)
            scheduleSave()
        }
    }

    func unregister(_ state: AppState) {
        states.removeAll { $0 === state }
        stateObservers.removeValue(forKey: ObjectIdentifier(state))
        if activeState === state { activeState = states.last }
        scheduleSave()
    }

    func setActive(_ state: AppState) {
        activeState = state
        scheduleSave()
    }

    /// Open `url` in the front window (as a new tab), or queue it until a window
    /// exists — or, at launch, until the last session's windows are restored.
    func open(_ url: URL) {
        if let state = activeState, !isRestoring {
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

    // MARK: - Session restore

    /// Whether launches restore the last session (the General setting).
    var restoresSession: Bool { session != nil && settings?.reopenWindowsAtLaunch == true }

    /// Opens a restore window (`openWindow(id: "restore")`), installed by
    /// the first window's view, since only SwiftUI views can open scene
    /// windows. Restore windows come from their own window group so they
    /// register as `requested` — the only way to tell them apart from
    /// windows the system opens at launch.
    var openWindow: (() -> Void)?

    /// Saved windows still waiting for a window to restore into. After the
    /// restore ends (timeout, quit) whatever is left stays here: it's still
    /// saved with the session (see `currentSnapshot`) and late restore
    /// windows still take it, so a slow launch never loses saved windows.
    private var restoreQueue: [WindowSnapshot] = []
    /// Restore windows opened that haven't registered yet. Never reset: a
    /// late one must still be recognized as ours.
    private(set) var windowsRequested = 0
    private var restoreStarted = false
    /// True from the first window's registration until every saved window is
    /// restored. Files opened meanwhile (a Finder double-click that launched
    /// the app) wait, then go to the front window — the restored front one.
    private(set) var isRestoring = false
    private var restoreTimeout: DispatchWorkItem?
    /// How long to wait for a requested window before giving up on the rest.
    var restoreWindowTimeout: TimeInterval = 5

    private func beginRestore() {
        restoreStarted = true
        guard restoresSession, let snapshot = session?.load(), !snapshot.windows.isEmpty else { return }
        restoreQueue = snapshot.windows
        isRestoring = true
    }

    /// Ask for one more window, which restores the next saved window when it
    /// registers. Deferred a tick so windows the system is opening anyway
    /// (e.g. macOS's own window restoration) register first and take their
    /// share of the saved windows instead of getting duplicates.
    private func requestRestoreWindow() {
        restoreTimeout?.cancel()
        let timeout = DispatchWorkItem { [weak self] in self?.finishRestore() }
        restoreTimeout = timeout
        DispatchQueue.main.asyncAfter(deadline: .now() + restoreWindowTimeout, execute: timeout)
        DispatchQueue.main.async { [weak self] in
            // Windows already asked for will each take a saved window.
            guard let self, self.isRestoring, self.restoreQueue.count > self.windowsRequested else { return }
            guard let openWindow = self.openWindow else { self.finishRestore(); return }
            self.windowsRequested += 1
            openWindow()
        }
    }

    private func finishRestore() {
        guard isRestoring else { return }
        restoreTimeout?.cancel()
        restoreTimeout = nil
        isRestoring = false
        if let state = activeState { flushPending(to: state) }
        scheduleSave()
    }

    /// A restore window whose saved window was taken by another window:
    /// drop it from the registry and close it (now, or once its NSWindow is
    /// known — `WindowRootView` checks `closeWindowRequested` on attach).
    private func closeSurplusWindow(_ state: AppState) {
        state.closeWindowRequested = true
        unregister(state)
        // Not synchronously: this runs inside the window's own onAppear, and
        // closing it there would tear down its hosting window mid-update.
        // (If the window isn't attached yet, the attach callback closes it.)
        DispatchQueue.main.async { [weak state] in state?.hostWindow?.close() }
    }

    // MARK: - Session saving

    private var stateObservers: [ObjectIdentifier: AnyCancellable] = [:]
    private var pendingSave: DispatchWorkItem?
    /// Set by `prepareForTermination()`: quitting is certain.
    private(set) var isTerminating = false
    /// Debounce for saving after changes, so a crash loses at most this much.
    var saveDelay: TimeInterval = 1

    private func observe(_ state: AppState) {
        stateObservers[ObjectIdentifier(state)] = state.objectWillChange.sink { [weak self] _ in
            self?.scheduleSave()
        }
    }

    private func scheduleSave() {
        guard session != nil, !isTerminating, !isRestoring else { return }
        pendingSave?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.saveSession() }
        pendingSave = work
        // objectWillChange fires before the change lands; saving later reads
        // the new values.
        DispatchQueue.main.asyncAfter(deadline: .now() + saveDelay, execute: work)
    }

    /// The session as it would be saved now: saved windows no window has
    /// claimed yet (a restore that timed out or was cut short by quitting),
    /// then every open window, the front one last.
    func currentSnapshot() -> SessionSnapshot {
        var ordered = states
        if let active = activeState, let i = ordered.firstIndex(where: { $0 === active }) {
            ordered.append(ordered.remove(at: i))
        }
        return SessionSnapshot(windows: restoreQueue + ordered.map { $0.sessionSnapshot() })
    }

    /// Save (or, with the setting off, forget) the session now.
    func saveSession() {
        pendingSave?.cancel()
        pendingSave = nil
        guard let session, !isTerminating, !isRestoring else { return }
        if restoresSession {
            session.save(currentSnapshot())
        } else {
            session.clear()
        }
    }

    /// Called once quitting is certain (after the unsaved-changes guard):
    /// save the session, then ignore the window closings that follow, which
    /// would otherwise save an empty session.
    func prepareForTermination() {
        if isRestoring { finishRestore() }
        saveSession()
        isTerminating = true
    }
}

// MARK: - Key-window observer

/// Invisible helper that finds its hosting `NSWindow` and reports when that
/// window becomes key, so the ``WindowManager`` can track the active window.
struct WindowActivationObserver: NSViewRepresentable {
    let onActivate: () -> Void
    /// Called once with the hosting window when it's first found.
    var onAttach: ((NSWindow) -> Void)? = nil

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { context.coordinator.attach(to: view.window) }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async { context.coordinator.attach(to: nsView.window) }
    }

    func makeCoordinator() -> Coordinator { Coordinator(onActivate: onActivate, onAttach: onAttach) }

    final class Coordinator {
        private let onActivate: () -> Void
        private let onAttach: ((NSWindow) -> Void)?
        private weak var window: NSWindow?
        private var observer: NSObjectProtocol?

        init(onActivate: @escaping () -> Void, onAttach: ((NSWindow) -> Void)?) {
            self.onActivate = onActivate
            self.onAttach = onAttach
        }

        func attach(to window: NSWindow?) {
            guard let window, window !== self.window else { return }
            self.window = window
            onAttach?(window)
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
