// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

@MainActor
final class ExportThemeTests: XCTestCase {

    // MARK: - Raw value round-tripping

    func testMatchSelectedRawValueRoundTrips() {
        XCTAssertEqual(ExportTheme.matchSelected.rawValue, "match-selected")
        XCTAssertEqual(ExportTheme(rawValue: "match-selected"), .matchSelected)
    }

    func testFixedRawValueRoundTrips() {
        XCTAssertEqual(ExportTheme.fixed(.dracula).rawValue, "dracula")
        XCTAssertEqual(ExportTheme(rawValue: "dracula"), .fixed(.dracula))
    }

    func testAutoIsNotAValidFixedTheme() {
        // Auto is excluded — matchSelected already covers the dynamic case.
        XCTAssertNil(ExportTheme(rawValue: "auto"))
    }

    func testUnknownRawValueIsNil() {
        XCTAssertNil(ExportTheme(rawValue: "not-a-theme"))
    }

    // MARK: - allCases

    func testAllCasesStartsWithMatchSelectedAndExcludesAuto() {
        let all = ExportTheme.allCases
        XCTAssertEqual(all.first, .matchSelected)
        XCTAssertTrue(all.contains(.fixed(.dracula)))
        XCTAssertFalse(all.contains(.fixed(.auto)))
        // matchSelected + every markdown theme except auto.
        XCTAssertEqual(all.count, 1 + MarkdownTheme.allCases.filter { $0 != .auto }.count)
    }

    // MARK: - Color resolution

    func testMatchSelectedUsesTheGivenMarkdownTheme() {
        let colors = ExportTheme.matchSelected.resolvedColors(markdownTheme: .githubDark, appIsDark: false)
        XCTAssertEqual(colors.background, MarkdownTheme.githubDark.colors.background)
    }

    func testMatchSelectedWithAutoFollowsAppIsDark() {
        let dark = ExportTheme.matchSelected.resolvedColors(markdownTheme: .auto, appIsDark: true)
        let light = ExportTheme.matchSelected.resolvedColors(markdownTheme: .auto, appIsDark: false)
        XCTAssertEqual(dark.background, MarkdownTheme.githubDimmed.colors.background)
        XCTAssertEqual(light.background, MarkdownTheme.githubLight.colors.background)
    }

    func testFixedIgnoresTheSelectedMarkdownTheme() {
        let colors = ExportTheme.fixed(.nord).resolvedColors(markdownTheme: .githubLight, appIsDark: false)
        XCTAssertEqual(colors.background, MarkdownTheme.nord.colors.background)
    }

    // MARK: - SettingsStore persistence

    func testSettingsStoreDefaultsToMatchSelected() {
        let suite = "ExportThemeTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertEqual(SettingsStore(defaults: defaults).exportTheme, .matchSelected)
    }

    func testSettingsStorePersistsFixedTheme() {
        let suite = "ExportThemeTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        SettingsStore(defaults: defaults).exportTheme = .fixed(.dracula)
        XCTAssertEqual(SettingsStore(defaults: defaults).exportTheme, .fixed(.dracula))
    }
}
