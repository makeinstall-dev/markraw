// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

final class PDFExportThemeTests: XCTestCase {

    // MARK: - Raw value round-tripping

    func testMatchSelectedRawValueRoundTrips() {
        XCTAssertEqual(PDFExportTheme.matchSelected.rawValue, "match-selected")
        XCTAssertEqual(PDFExportTheme(rawValue: "match-selected"), .matchSelected)
    }

    func testFixedRawValueRoundTrips() {
        XCTAssertEqual(PDFExportTheme.fixed(.dracula).rawValue, "dracula")
        XCTAssertEqual(PDFExportTheme(rawValue: "dracula"), .fixed(.dracula))
    }

    func testAutoIsNotAValidFixedTheme() {
        // Auto is excluded — matchSelected already covers the dynamic case.
        XCTAssertNil(PDFExportTheme(rawValue: "auto"))
    }

    func testUnknownRawValueIsNil() {
        XCTAssertNil(PDFExportTheme(rawValue: "not-a-theme"))
    }

    // MARK: - allCases

    func testAllCasesStartsWithMatchSelectedAndExcludesAuto() {
        let all = PDFExportTheme.allCases
        XCTAssertEqual(all.first, .matchSelected)
        XCTAssertTrue(all.contains(.fixed(.dracula)))
        XCTAssertFalse(all.contains(.fixed(.auto)))
        // matchSelected + every markdown theme except auto.
        XCTAssertEqual(all.count, 1 + MarkdownTheme.allCases.filter { $0 != .auto }.count)
    }

    // MARK: - Color resolution

    func testMatchSelectedUsesTheGivenMarkdownTheme() {
        let colors = PDFExportTheme.matchSelected.resolvedColors(markdownTheme: .githubDark, appIsDark: false)
        XCTAssertEqual(colors.background, MarkdownTheme.githubDark.colors.background)
    }

    func testMatchSelectedWithAutoFollowsAppIsDark() {
        let dark = PDFExportTheme.matchSelected.resolvedColors(markdownTheme: .auto, appIsDark: true)
        let light = PDFExportTheme.matchSelected.resolvedColors(markdownTheme: .auto, appIsDark: false)
        XCTAssertEqual(dark.background, MarkdownTheme.githubDark.colors.background)
        XCTAssertEqual(light.background, MarkdownTheme.githubLight.colors.background)
    }

    func testFixedIgnoresTheSelectedMarkdownTheme() {
        let colors = PDFExportTheme.fixed(.nord).resolvedColors(markdownTheme: .githubLight, appIsDark: false)
        XCTAssertEqual(colors.background, MarkdownTheme.nord.colors.background)
    }

    // MARK: - SettingsStore persistence

    func testSettingsStoreDefaultsToMatchSelected() {
        let suite = "PDFExportThemeTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertEqual(SettingsStore(defaults: defaults).pdfExportTheme, .matchSelected)
    }

    func testSettingsStorePersistsFixedTheme() {
        let suite = "PDFExportThemeTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        SettingsStore(defaults: defaults).pdfExportTheme = .fixed(.dracula)
        XCTAssertEqual(SettingsStore(defaults: defaults).pdfExportTheme, .fixed(.dracula))
    }
}
