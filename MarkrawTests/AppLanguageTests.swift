// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

final class AppLanguageTests: XCTestCase {

    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUpWithError() throws {
        suiteName = "AppLanguageTests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDownWithError() throws {
        defaults.removePersistentDomain(forName: suiteName)
    }

    func testDefaultsToSystemWhenNoOverride() {
        XCTAssertEqual(AppLanguage.current(defaults: defaults), .system)
    }

    func testSystemHasNoLanguageCode() {
        XCTAssertNil(AppLanguage.system.languageCode)
        XCTAssertEqual(AppLanguage.portugueseBrazil.languageCode, "pt-BR")
        XCTAssertEqual(AppLanguage.norwegianBokmal.languageCode, "nb")
    }

    func testApplyingALanguageSetsBothOverrideAndAppleLanguages() {
        AppLanguage.german.apply(defaults: defaults)

        XCTAssertEqual(AppLanguage.current(defaults: defaults), .german)
        XCTAssertEqual(defaults.stringArray(forKey: "AppleLanguages"), ["de"])
    }

    func testApplyingSystemClearsAppleLanguagesOverride() {
        AppLanguage.polish.apply(defaults: defaults)
        XCTAssertEqual(defaults.stringArray(forKey: "AppleLanguages"), ["pl"])

        AppLanguage.system.apply(defaults: defaults)

        // Selecting System Default clears our own override so the app follows
        // the system again. (We can't assert AppleLanguages is nil here: it is a
        // global NSGlobalDomain key, so reading it from any suite falls back to
        // the system value — in `.standard`, removing the app-domain entry is
        // what reverts to the system language.)
        XCTAssertEqual(AppLanguage.current(defaults: defaults), .system)
        XCTAssertNotEqual(defaults.stringArray(forKey: "AppleLanguages"), ["pl"])
    }

    func testEveryNonSystemCaseHasADistinctEndonym() {
        let names = AppLanguage.allCases.map { $0.displayName }
        XCTAssertEqual(names.count, Set(names).count, "Display names should be unique")
        XCTAssertEqual(AppLanguage.norwegianBokmal.displayName, "Norsk bokmål")
    }
}
