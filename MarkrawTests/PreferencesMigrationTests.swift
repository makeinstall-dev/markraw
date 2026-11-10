// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

/// The one-time move from the legacy process-name domain (`Markraw`) into the
/// bundle-id domain. Only throwaway suites — never the real domains.
@MainActor
final class PreferencesMigrationTests: XCTestCase {

    private func suite(_ label: String) -> (UserDefaults, String) {
        let name = "PreferencesMigrationTests-\(label)-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        addTeardownBlock { defaults.removePersistentDomain(forName: name) }
        return (defaults, name)
    }

    func testCopiesEveryLegacyKeyAndSetsTheFlag() {
        let (target, _) = suite("target")
        let legacy: [String: Any] = [
            "favoritePaths": ["/a.md", "/b,c.md"],
            "markdownTheme": "dracula",
            "editorFontSize": 15.0,
            "showAllFiles": true,
            "AppleLanguages": ["pt-BR"],
            "sessionSnapshot": Data("{}".utf8),
            "NSWindow Frame main-AppWindow-1": "0 0 800 600 0 0 1440 900 ",
        ]
        let copied = PreferencesMigration.migrate(legacy: legacy, into: target)
        XCTAssertEqual(copied, legacy.keys.sorted())
        XCTAssertEqual(target.stringArray(forKey: "favoritePaths"), ["/a.md", "/b,c.md"])
        XCTAssertEqual(target.string(forKey: "markdownTheme"), "dracula")
        XCTAssertEqual(target.double(forKey: "editorFontSize"), 15)
        XCTAssertTrue(target.bool(forKey: "showAllFiles"))
        XCTAssertEqual(target.stringArray(forKey: "AppleLanguages"), ["pt-BR"])
        XCTAssertEqual(target.data(forKey: "sessionSnapshot"), Data("{}".utf8))
        XCTAssertTrue(target.bool(forKey: PreferencesMigration.doneKey))
        // Stores read the migrated values through their normal API.
        XCTAssertEqual(SettingsStore(defaults: target).editorFontSize, 15)
    }

    func testLegacyWinsConflictsAndNewOnlyKeysAreKept() {
        let (target, _) = suite("target")
        target.set("nord", forKey: "markdownTheme")
        target.set("keep-me", forKey: "onlyInNew")
        PreferencesMigration.migrate(legacy: ["markdownTheme": "dracula"], into: target)
        XCTAssertEqual(target.string(forKey: "markdownTheme"), "dracula")
        XCTAssertEqual(target.string(forKey: "onlyInNew"), "keep-me")
    }

    func testRunsOnlyOnce() {
        let (target, _) = suite("target")
        PreferencesMigration.migrate(legacy: ["markdownTheme": "dracula"], into: target)
        target.set("nord", forKey: "markdownTheme") // the user changes it later
        let again = PreferencesMigration.migrate(legacy: ["markdownTheme": "dracula"], into: target)
        XCTAssertEqual(again, [])
        XCTAssertEqual(target.string(forKey: "markdownTheme"), "nord")
    }

    func testNoLegacyDomainJustSetsTheFlag() {
        let (target, _) = suite("target")
        XCTAssertEqual(PreferencesMigration.migrate(legacy: nil, into: target), [])
        XCTAssertTrue(target.bool(forKey: PreferencesMigration.doneKey))
    }

    // Reads a real persistent domain by name (as the app reads "Markraw"),
    // and leaves it untouched for rollback.
    func testMigratesFromANamedDomainAndLeavesItInPlace() {
        let (legacy, legacyName) = suite("legacy")
        legacy.set(["/x.md"], forKey: "favoritePaths")
        legacy.set("dateNewest", forKey: "sortOrder")
        let (target, _) = suite("target")
        let copied = PreferencesMigration.migrate(legacyDomain: legacyName, into: target)
        XCTAssertEqual(copied, ["favoritePaths", "sortOrder"])
        XCTAssertEqual(target.stringArray(forKey: "favoritePaths"), ["/x.md"])
        XCTAssertEqual(legacy.stringArray(forKey: "favoritePaths"), ["/x.md"], "old domain kept")
        XCTAssertNil(legacy.object(forKey: PreferencesMigration.doneKey))
    }

    // The launch hook, on throwaway suites only: skipped in the test host,
    // migrates otherwise.
    func testLaunchHookSkipsTestHostAndMigratesOtherwise() {
        let (legacy, legacyName) = suite("legacy")
        legacy.set("dracula", forKey: "markdownTheme")
        let (target, _) = suite("target")

        PreferencesMigration.runAtLaunch(environment: ["XCTestConfigurationFilePath": "/x"],
                                         legacyDomain: legacyName, into: target)
        XCTAssertNil(target.object(forKey: "markdownTheme"))
        XCTAssertNil(target.object(forKey: PreferencesMigration.doneKey))

        PreferencesMigration.runAtLaunch(environment: [:], legacyDomain: legacyName, into: target)
        XCTAssertEqual(target.string(forKey: "markdownTheme"), "dracula")
        XCTAssertTrue(target.bool(forKey: PreferencesMigration.doneKey))
    }

    func testAppBundleHasItsIdentifier() {
        XCTAssertEqual(Bundle.main.bundleIdentifier, "com.carlosroberto.markraw")
        XCTAssertEqual(Bundle.main.object(forInfoDictionaryKey: "CFBundleExecutable") as? String, "Markraw")
        let appex = Bundle.main.builtInPlugInsURL?.appendingPathComponent("QuickLookExtension.appex")
        XCTAssertEqual(appex.flatMap(Bundle.init(url:))?.bundleIdentifier, "com.carlosroberto.markraw.quicklook")
    }
}
