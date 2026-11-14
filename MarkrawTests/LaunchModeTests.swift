// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

/// UI-test mode (`MARKRAW_UI_TEST`): detection, the session switch, the
/// scene arguments, and the throwaway defaults suite.
final class LaunchModeTests: XCTestCase {

    // MARK: - Mode and session

    func testUITestModeNeedsTheVariableSetToOne() {
        XCTAssertTrue(LaunchMode.isUITest(environment: ["MARKRAW_UI_TEST": "1"]))
        XCTAssertFalse(LaunchMode.isUITest(environment: [:]))
        XCTAssertFalse(LaunchMode.isUITest(environment: ["MARKRAW_UI_TEST": "0"]))
        XCTAssertFalse(LaunchMode.isUITest(environment: ["MARKRAW_UI_TEST": ""]))
    }

    func testSessionPersistsOnlyInANormalLaunch() {
        XCTAssertTrue(LaunchMode.persistsSession(environment: [:]))
        XCTAssertFalse(LaunchMode.persistsSession(environment: ["XCTestConfigurationFilePath": "/x.xctestconfiguration"]))
        XCTAssertFalse(LaunchMode.persistsSession(environment: ["MARKRAW_UI_TEST": "1"]))
    }

    func testThisTestHostIsNotInUITestMode() {
        // The unit tests run inside the app without MARKRAW_UI_TEST: the app
        // defaults stay `.standard` (tests isolate themselves with suites).
        XCTAssertFalse(LaunchMode.isUITest)
        XCTAssertEqual(LaunchMode.scene, LaunchMode.Scene())
    }

    func testMigrationIsSkippedInUITestMode() throws {
        let (target, name) = try suite()
        defer { target.removePersistentDomain(forName: name) }
        let (legacy, legacyName) = try suite()
        defer { legacy.removePersistentDomain(forName: legacyName) }
        legacy.set("dark", forKey: "appTheme")

        PreferencesMigration.runAtLaunch(environment: ["MARKRAW_UI_TEST": "1"],
                                         legacyDomain: legacyName, into: target)
        XCTAssertNil(target.persistentDomain(forName: name)?["appTheme"])
        XCTAssertFalse(target.bool(forKey: PreferencesMigration.doneKey))
    }

    func testUITestModeRefusesTheRealBundleId() {
        let uiTest = ["MARKRAW_UI_TEST": "1"]
        XCTAssertNotNil(LaunchMode.refusalReason(bundleIdentifier: "com.carlosroberto.markraw", environment: uiTest))
        XCTAssertNil(LaunchMode.refusalReason(bundleIdentifier: "com.carlosroberto.markraw.screenshots", environment: uiTest))
        // A normal launch, and the unit-test host, run under the real id.
        XCTAssertNil(LaunchMode.refusalReason(bundleIdentifier: "com.carlosroberto.markraw", environment: [:]))
        XCTAssertNil(LaunchMode.refusalReason(bundleIdentifier: "com.carlosroberto.markraw",
                                              environment: ["XCTestConfigurationFilePath": "/x.xctestconfiguration"]))
    }

    // MARK: - Scene arguments

    func testParsesEveryArgument() {
        let scene = LaunchMode.Scene(arguments: [
            "MarkrawSceneFolder": "/tmp/samples",
            "MarkrawSceneFile": "/tmp/samples/basics.md",
            "MarkrawSceneViewMode": "split",
            "MarkrawSceneAppTheme": "dark",
            "MarkrawSceneMarkdownTheme": "github-dark",
            "MarkrawSceneWindowSize": "1280x800",
            "MarkrawSceneSidebarPanel": "favorites",
            "MarkrawSceneTOC": "YES",
        ])
        XCTAssertEqual(scene.folder?.path, "/tmp/samples")
        XCTAssertEqual(scene.file?.path, "/tmp/samples/basics.md")
        XCTAssertEqual(scene.viewMode, .split)
        XCTAssertEqual(scene.appTheme, .dark)
        XCTAssertEqual(scene.markdownTheme, .githubDark)
        XCTAssertEqual(scene.windowSize, CGSize(width: 1280, height: 800))
        XCTAssertEqual(scene.sidebarPanel, .favorites)
        XCTAssertEqual(scene.showTOC, true)
    }

    func testIgnoresMalformedAndUnknownValues() {
        let scene = LaunchMode.Scene(arguments: [
            "MarkrawSceneFolder": "relative/path",
            "MarkrawSceneFile": "",
            "MarkrawSceneViewMode": "fullscreen",
            "MarkrawSceneAppTheme": "sepia",
            "MarkrawSceneMarkdownTheme": "github",
            "MarkrawSceneWindowSize": "1280",
            "MarkrawSceneSidebarPanel": "outline",
            "MarkrawSceneTOC": "maybe",
            "SomethingElse": "x",
        ])
        XCTAssertEqual(scene, LaunchMode.Scene())
    }

    func testTOCAcceptsBooleansAndNumbers() {
        XCTAssertEqual(LaunchMode.Scene(arguments: ["MarkrawSceneTOC": "NO"]).showTOC, false)
        XCTAssertEqual(LaunchMode.Scene(arguments: ["MarkrawSceneTOC": false]).showTOC, false)
        XCTAssertEqual(LaunchMode.Scene(arguments: ["MarkrawSceneTOC": NSNumber(value: 1)]).showTOC, true)
    }

    func testSaveDirectoryIsSeededIntoTheSaveMemory() throws {
        let scene = LaunchMode.Scene(arguments: ["MarkrawSceneSaveDirectory": "/tmp/out"])
        XCTAssertEqual(scene.saveDirectory?.path, "/tmp/out")
        XCTAssertNil(LaunchMode.Scene(arguments: ["MarkrawSceneSaveDirectory": "relative/out"]).saveDirectory)

        let name = "LaunchModeTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        scene.writePreferences(to: defaults)
        var memory = PanelDirectoryMemory(defaults: defaults)
        memory.directoryExists = { $0 == "/tmp/out" }
        XCTAssertEqual(memory.directory(for: .save)?.path, "/tmp/out")
        XCTAssertNil(memory.directory(for: .open))
    }

    func testWindowSize() {
        XCTAssertEqual(LaunchMode.Scene.parseSize("1440X900"), CGSize(width: 1440, height: 900))
        XCTAssertNil(LaunchMode.Scene.parseSize("0x800"))
        XCTAssertNil(LaunchMode.Scene.parseSize("wide"))
        XCTAssertNil(LaunchMode.Scene.parseSize("1x2x3"))
    }

    // MARK: - Throwaway defaults

    func testUITestSuiteIsEmptiedAndSeededWithTheScene() throws {
        let name = "LaunchModeTests-\(UUID().uuidString)"
        let stale = try XCTUnwrap(UserDefaults(suiteName: name))
        stale.set(["/old/favorite.md"], forKey: "favoritePaths")
        stale.set("nord", forKey: "markdownTheme")

        var scene = LaunchMode.Scene()
        scene.appTheme = .light
        scene.markdownTheme = .githubLight
        scene.showTOC = false
        let defaults = LaunchMode.uiTestDefaults(scene: scene, suiteName: name)
        defer { defaults.removePersistentDomain(forName: name) }

        let stored = defaults.persistentDomain(forName: name) ?? [:]
        XCTAssertNil(stored["favoritePaths"], "a previous run's data must be gone")
        XCTAssertEqual(stored["appTheme"] as? String, "light")
        XCTAssertEqual(stored["markdownTheme"] as? String, "github-light")
        XCTAssertEqual(stored["showTOC"] as? Bool, false)
    }

    @MainActor
    func testStoresOnTheSuiteWriteToTheSuite() throws {
        let name = "LaunchModeTests-\(UUID().uuidString)"
        let defaults = LaunchMode.uiTestDefaults(scene: LaunchMode.Scene(), suiteName: name)
        defer { defaults.removePersistentDomain(forName: name) }

        let settings = SettingsStore(defaults: defaults)
        settings.sortOrder = .dateNewest
        let favorites = FavoritesStore(defaults: defaults)
        favorites.toggle(URL(fileURLWithPath: "/tmp/a.md"))

        let stored = defaults.persistentDomain(forName: name) ?? [:]
        XCTAssertNotNil(stored["sortOrder"])
        XCTAssertEqual(stored["favoritePaths"] as? [String], ["/tmp/a.md"])
    }

    // MARK: - No new `.standard` uses

    /// Everything the app reads or writes goes through `LaunchMode.defaults`
    /// (and `@AppStorage` through `.defaultAppStorage`), so UI tests get the
    /// throwaway suite. A new `UserDefaults.standard` would bypass it.
    func testAppSourcesUseLaunchModeDefaults() throws {
        let sources = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Markraw")
        // file name → the lines allowed to name `.standard`
        let allowed: [String: [String]] = [
            // The switch itself, and the (never-persisted) argument domain.
            "LaunchMode.swift": ["guard isUITest else { return .standard }",
                                 "UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)"],
            // AppKit's key, in the registration domain: not persisted.
            "MarkrawApp.swift": ["UserDefaults.standard.register(defaults: [\"ApplePersistenceIgnoreState\": true])"],
            // The real migration target; it returns early in a UI test.
            "PreferencesMigration.swift": ["into target: UserDefaults = .standard) {"],
        ]
        let enumerator = try XCTUnwrap(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil))
        var offenders: [String] = []
        var scanned = 0
        for case let url as URL in enumerator where url.pathExtension == "swift" {
            scanned += 1
            let lines = try String(contentsOf: url, encoding: .utf8).components(separatedBy: .newlines)
            for (index, line) in lines.enumerated() {
                let code = line.trimmingCharacters(in: .whitespaces)
                guard !code.hasPrefix("//"),
                      code.contains("UserDefaults.standard") || code.contains(".standard)")
                        || code.contains("UserDefaults()")
                        || code.contains("= .standard") || code.contains("return .standard")
                else { continue }
                if allowed[url.lastPathComponent]?.contains(where: { code.contains($0) }) == true { continue }
                offenders.append("\(url.lastPathComponent):\(index + 1): \(code)")
            }
        }
        XCTAssertGreaterThan(scanned, 20, "didn't find the app sources at \(sources.path)")
        XCTAssertEqual(offenders, [], "use LaunchMode.defaults instead of UserDefaults.standard / UserDefaults()")
    }

    // MARK: - Helpers

    private func suite() throws -> (UserDefaults, String) {
        let name = "LaunchModeTests-\(UUID().uuidString)"
        return (try XCTUnwrap(UserDefaults(suiteName: name)), name)
    }
}
