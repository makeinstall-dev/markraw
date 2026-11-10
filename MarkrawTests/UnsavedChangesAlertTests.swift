// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

/// The quit-with-unsaved-changes alert body mixes a plural substitution with a
/// second argument. A catalog value that reads the second argument with a bare
/// `%@` makes Foundation treat the count as an object and crash, so format
/// every localization the app ships with real arguments.
final class UnsavedChangesAlertTests: XCTestCase {
    private func localizationBundles() throws -> [(String, Bundle)] {
        let paths = Bundle.main.paths(forResourcesOfType: "lproj", inDirectory: nil)
        let bundles = paths.compactMap { path -> (String, Bundle)? in
            guard let bundle = Bundle(path: path) else { return nil }
            return (URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent, bundle)
        }
        // en + 14 translations; guards against the lookup silently finding none.
        XCTAssertGreaterThanOrEqual(bundles.count, 15, "expected every .lproj in the app bundle")
        return bundles
    }

    func testMessageFormatsInEveryLocalization() throws {
        for (language, bundle) in try localizationBundles() {
            for count in [1, 2, 5, 22] {
                let names = (1...count).map { "file\($0).md" }.joined(separator: ", ")
                let message = AppDelegate.unsavedChangesMessage(count: count, fileNames: names, bundle: bundle)
                XCTAssertTrue(message.contains(names), "\(language) count \(count): names missing in \"\(message)\"")
                XCTAssertTrue(message.contains("\(count)"), "\(language) count \(count): count missing in \"\(message)\"")
            }
        }
    }

    func testEnglishPluralForms() throws {
        let bundle = try XCTUnwrap(Bundle.main.path(forResource: "en", ofType: "lproj").flatMap(Bundle.init(path:)))
        XCTAssertEqual(AppDelegate.unsavedChangesMessage(count: 1, fileNames: "a.md", bundle: bundle),
                       "1 file has unsaved changes: a.md")
        XCTAssertEqual(AppDelegate.unsavedChangesMessage(count: 2, fileNames: "a.md, b.md", bundle: bundle),
                       "2 files have unsaved changes: a.md, b.md")
    }
}
