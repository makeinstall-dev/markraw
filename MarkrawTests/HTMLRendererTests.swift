// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

final class HTMLRendererTests: XCTestCase {
    private func page(_ markdown: String, standalone: Bool = false) -> String {
        HTMLRenderer.page(markdown: markdown, themeColors: MarkdownTheme.githubLight.colors,
                          fontSize: 16, contentMaxWidth: 980, imageMaxWidth: 100,
                          fileDir: "/tmp", standalone: standalone)
    }

    private func csp(_ html: String) throws -> String {
        let range = try XCTUnwrap(html.range(of: #"Content-Security-Policy" content="[^"]*""#, options: .regularExpression))
        return String(html[range])
    }

    // Scripts/styles may come from the bundled-assets host only — never from
    // the local host that serves the user's folders, nor any other origin.
    @MainActor
    func testCSPAllowsOnlyTheAssetsHostForScripts() throws {
        let policy = try csp(page("# Hi"))
        XCTAssertEqual(HTMLRenderer.assetsOrigin,
                       "\(PreviewSchemeHandler.scheme)://\(PreviewSchemeHandler.assetsHost)")
        XCTAssertTrue(policy.contains("script-src 'unsafe-inline' markraw-preview://assets;"), policy)
        XCTAssertTrue(policy.contains("style-src 'unsafe-inline' markraw-preview://assets;"), policy)
        XCTAssertFalse(policy.contains("unsafe-eval"), policy)
        XCTAssertTrue(policy.contains("connect-src 'none'"), policy)
    }
}
