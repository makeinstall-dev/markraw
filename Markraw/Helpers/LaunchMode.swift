// SPDX-License-Identifier: GPL-3.0-or-later

import AppKit

/// How this process was launched: normally, or by a UI test.
///
/// Every UI test launches the app with `MARKRAW_UI_TEST=1` in its
/// environment. In that mode the app keeps its preferences in a throwaway
/// suite (``uiTestSuiteName``, emptied at launch) instead of
/// `UserDefaults.standard`, saves and restores no session, skips the
/// preferences migration, and reads scene arguments (``Scene``) that set up
/// what a test needs. Outside it, none of that happens: a stray
/// `-MarkrawScene…` argument can't change a user's app.
///
/// Nonisolated and parameterized on the environment so it's unit-testable.
enum LaunchMode {
    static let uiTestVariable = "MARKRAW_UI_TEST"
    static let uiTestSuiteName = "com.carlosroberto.markraw.uitest"

    static func isUITest(environment: [String: String]) -> Bool {
        environment[uiTestVariable] == "1"
    }

    /// Whether the session is saved and restored. Never in the unit-test host
    /// (`XCTestConfigurationFilePath`: the tests run inside the app, in the
    /// real defaults domain) nor in a UI test.
    static func persistsSession(environment: [String: String]) -> Bool {
        environment["XCTestConfigurationFilePath"] == nil && !isUITest(environment: environment)
    }

    /// The real app's bundle id: a UI test must never run under it.
    static let realBundleIdentifier = "com.carlosroberto.markraw"

    /// Why this launch must stop, or nil to go on: UI-test mode in a build
    /// under the real bundle id (e.g. the UI tests run in the Debug
    /// configuration). AppKit would write window frames, saved state and
    /// Launch Services records for the user's real Markraw; only the
    /// `Screenshots` configuration's ids are safe.
    static func refusalReason(bundleIdentifier: String?, environment: [String: String]) -> String? {
        guard isUITest(environment: environment),
              bundleIdentifier == realBundleIdentifier else { return nil }
        return "Markraw: \(uiTestVariable)=1 under the real bundle id \(realBundleIdentifier). "
            + "UI tests run only in the Screenshots configuration (make screenshots). Quitting."
    }

    /// Exit before any window or store exists if ``refusalReason`` says so.
    static func refuseUnsafeLaunch(bundle: Bundle = .main,
                                   environment: [String: String] = ProcessInfo.processInfo.environment) {
        guard let reason = refusalReason(bundleIdentifier: bundle.bundleIdentifier,
                                         environment: environment) else { return }
        FileHandle.standardError.write(Data((reason + "\n").utf8))
        exit(78) // EX_CONFIG
    }

    /// This process's mode.
    static let isUITest = isUITest(environment: ProcessInfo.processInfo.environment)

    /// The scene a UI test asked for (empty outside UI-test mode).
    static let scene: Scene = isUITest
        ? Scene(arguments: UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain))
        : Scene()

    /// The defaults the app reads and writes: `.standard`, or in UI-test mode
    /// the throwaway suite, emptied and seeded with the scene's preferences
    /// on first use (before any store or `@AppStorage` reads it).
    static let defaults: UserDefaults = {
        guard isUITest else { return .standard }
        return uiTestDefaults(scene: scene)
    }()

    /// Empty the UI-test suite and write the scene's preferences into it.
    static func uiTestDefaults(scene: Scene, suiteName: String = uiTestSuiteName) -> UserDefaults {
        guard let suite = UserDefaults(suiteName: suiteName) else {
            fatalError("could not create UserDefaults suite \(suiteName)")
        }
        suite.removePersistentDomain(forName: suiteName)
        scene.writePreferences(to: suite)
        return suite
    }

    // MARK: - Scene arguments

    /// What a UI test sets up, from `-MarkrawScene… <value>` launch arguments
    /// (the argument domain: seen by `UserDefaults.standard`, never persisted).
    struct Scene: Equatable {
        var folder: URL?
        var file: URL?
        var viewMode: ViewMode?
        var appTheme: AppTheme?
        var markdownTheme: MarkdownTheme?
        var windowSize: CGSize?
        var sidebarPanel: SidebarPanel?
        var showTOC: Bool?
        /// Where save and export panels open (the `lastSaveDirectory` memory).
        var saveDirectory: URL?

        enum Key {
            static let folder = "MarkrawSceneFolder"
            static let file = "MarkrawSceneFile"
            static let viewMode = "MarkrawSceneViewMode"
            static let appTheme = "MarkrawSceneAppTheme"
            static let markdownTheme = "MarkrawSceneMarkdownTheme"
            static let windowSize = "MarkrawSceneWindowSize"
            static let sidebarPanel = "MarkrawSceneSidebarPanel"
            static let showTOC = "MarkrawSceneTOC"
            static let saveDirectory = "MarkrawSceneSaveDirectory"
        }

        init() {}

        /// Parse the argument domain. Unknown or malformed values are ignored.
        init(arguments: [String: Any]) {
            func string(_ key: String) -> String? {
                guard let value = arguments[key] as? String, !value.isEmpty else { return nil }
                return value
            }
            func absoluteURL(_ key: String, directory: Bool) -> URL? {
                guard let path = string(key), path.hasPrefix("/") else { return nil }
                return URL(fileURLWithPath: path, isDirectory: directory).standardizedFileURL
            }
            folder = absoluteURL(Key.folder, directory: true)
            file = absoluteURL(Key.file, directory: false)
            saveDirectory = absoluteURL(Key.saveDirectory, directory: true)
            viewMode = string(Key.viewMode).flatMap(ViewMode.init(rawValue:))
            appTheme = string(Key.appTheme).flatMap(AppTheme.init(rawValue:))
            markdownTheme = string(Key.markdownTheme).flatMap(MarkdownTheme.init(rawValue:))
            windowSize = string(Key.windowSize).flatMap(Scene.parseSize)
            sidebarPanel = string(Key.sidebarPanel).flatMap(SidebarPanel.init(rawValue:))
            switch arguments[Key.showTOC] {
            case let flag as Bool: showTOC = flag
            case let number as NSNumber: showTOC = number.boolValue
            case let text as String:
                switch text.lowercased() {
                case "yes", "true", "1": showTOC = true
                case "no", "false", "0": showTOC = false
                default: showTOC = nil
                }
            default: showTOC = nil
            }
        }

        /// `1280x800` → 1280 × 800 points.
        static func parseSize(_ text: String) -> CGSize? {
            let parts = text.lowercased().split(separator: "x")
            guard parts.count == 2,
                  let width = Double(parts[0]), let height = Double(parts[1]),
                  width > 0, height > 0 else { return nil }
            return CGSize(width: width, height: height)
        }

        /// Themes, the TOC panel and the save directory are preferences: written into the suite so
        /// `@AppStorage` and `SettingsStore` read them from one place.
        func writePreferences(to defaults: UserDefaults) {
            if let appTheme { defaults.set(appTheme.rawValue, forKey: "appTheme") }
            if let markdownTheme { defaults.set(markdownTheme.rawValue, forKey: "markdownTheme") }
            if let showTOC { defaults.set(showTOC, forKey: "showTOC") }
            if let saveDirectory {
                defaults.set(saveDirectory.path, forKey: PanelDirectoryMemory.Bucket.save.rawValue)
            }
        }
    }
}

// MARK: - Applying the scene

/// Sets up ``LaunchMode/scene`` in the first window of a UI-test launch.
/// Only called in UI-test mode.
@MainActor
enum UITestScene {
    private static var appliedTo: ObjectIdentifier?
    private static var sizedWindow = false

    /// Open the scene's folder and file and set the view state, once, in the
    /// first window that appears.
    static func apply(to state: AppState, scene: LaunchMode.Scene = LaunchMode.scene) {
        guard appliedTo == nil else { return }
        appliedTo = ObjectIdentifier(state)
        // Add the folder without openFolder's initial-file pick, so a scene
        // with a file shows exactly one tab (as session restore does).
        if let folder = scene.folder {
            _ = state.workspace.addFolder(folder)
            state.updateFileWatchers()
        }
        if let file = scene.file {
            let inFolder = scene.folder.map { file.path.hasPrefix($0.path + "/") } ?? false
            if inFolder { state.selectFile(file) } else { state.openFile(file) }
        }
        if let mode = scene.viewMode { state.viewMode = mode }
        if let panel = scene.sidebarPanel { state.activeSidebarPanel = panel }
    }

    /// Size the first window's content to the scene's size, then center it.
    static func attach(_ window: NSWindow, state: AppState, scene: LaunchMode.Scene = LaunchMode.scene) {
        guard !sizedWindow, let size = scene.windowSize else { return }
        sizedWindow = true
        window.setContentSize(size)
        window.center()
        // No focused field: a blinking caret (the sidebar filter takes focus
        // at launch) would differ between screenshot runs.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { window.makeFirstResponder(nil) }
    }
}
