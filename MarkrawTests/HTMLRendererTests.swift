// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

final class HTMLRendererTests: XCTestCase {
    private func page(_ markdown: String, standalone: Bool = false) -> String {
        HTMLRenderer.page(markdown: markdown, themeColors: MarkdownTheme.githubLight.colors,
                          fontSize: 16, contentMaxWidth: 980, imageMaxWidth: 100,
                          fileDir: "/tmp", standalone: standalone)
    }

    // Front matter is a table above the document by default; turned off, the
    // block is dropped, and its lines never reach marked as Markdown.
    func testFrontMatterCanBeHidden() {
        let md = "---\ntitle: Hidden Title\n---\n# Body\n"
        let shown = HTMLRenderer.renderCall(markdown: md, fileDir: "")
        XCTAssertTrue(shown.contains("front-matter"))
        XCTAssertTrue(shown.contains("Hidden Title"))

        let hidden = HTMLRenderer.renderCall(markdown: md, fileDir: "", showFrontMatter: false)
        XCTAssertFalse(hidden.contains("front-matter"))
        XCTAssertFalse(hidden.contains("Hidden Title"))
        XCTAssertTrue(hidden.contains("# Body"))

        let page = HTMLRenderer.page(markdown: md, themeColors: MarkdownTheme.githubLight.colors,
                                     fontSize: 16, contentMaxWidth: 980, imageMaxWidth: 100,
                                     fileDir: "/tmp", showFrontMatter: false)
        XCTAssertFalse(page.contains("Hidden Title"))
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

    // MARK: Standalone export inlining

    func testDetection() {
        XCTAssertTrue(StandaloneLibraries.usesMermaid("```mermaid\ngraph TD\n```"))
        XCTAssertTrue(StandaloneLibraries.usesMermaid("> ~~~ mermaid\nA\n~~~"))
        // The renderer lowercases the fence language, so detection must too.
        XCTAssertTrue(StandaloneLibraries.usesMermaid("```Mermaid\ngraph TD\n```"))
        XCTAssertTrue(StandaloneLibraries.usesMath("```MATH\nx\n```"))
        XCTAssertFalse(StandaloneLibraries.usesMermaid("mermaid is a fish\n```js\nmermaid()\n```"))

        for md in ["$x$", "a $x^2$ b", "$$\nx\n$$", "text $$y$$", "$`a`$", "```math\nx\n```", "$a\\,$"] {
            XCTAssertTrue(StandaloneLibraries.usesMath(md), md)
        }
        for md in ["costs $5 and $10", "$5", "plain", "$ x$", "US$"] {
            XCTAssertFalse(StandaloneLibraries.usesMath(md), md)
        }
    }

    // Plain documents get no library code at all; the page only carries the
    // small shared render script.
    func testStandaloneInlinesNothingWithoutMathOrDiagrams() {
        let html = page("# Plain\n\nIt costs $5 and $10.\n", standalone: true)
        XCTAssertFalse(html.contains("KaTeX_AMS"), "no KaTeX CSS/fonts")
        XCTAssertFalse(html.contains("KaTeX parse error"), "no KaTeX code")
        XCTAssertFalse(html.contains("flowchart-v2"), "no Mermaid code")
        XCTAssertLessThan(html.utf8.count, 400_000)
    }

    func testStandaloneInlinesOnlyWhatIsUsed() {
        let math = page("$x^2$", standalone: true)
        let diagram = page("```mermaid\ngraph TD\nA-->B\n```", standalone: true)
        let mathSize = math.utf8.count, diagramSize = diagram.utf8.count
        let plainSize = page("x", standalone: true).utf8.count
        XCTAssertGreaterThan(mathSize - plainSize, 200_000, "KaTeX + base64 fonts inlined")
        XCTAssertLessThan(mathSize - plainSize, 1_500_000, "but not Mermaid")
        XCTAssertGreaterThan(diagramSize - plainSize, 2_000_000, "Mermaid inlined")
        XCTAssertFalse(diagram.contains("KaTeX_Main"), "but not KaTeX")
    }

    // KaTeX fonts become data: URIs (woff2 only), so the file is portable.
    func testStandaloneKaTeXFontsAreDataURIs() {
        let html = page("$x$", standalone: true)
        XCTAssertTrue(html.contains("url(data:font/woff2;base64,"))
        XCTAssertFalse(html.contains("url(fonts/"), "no relative font URLs left")
        XCTAssertFalse(html.contains(".ttf"))
    }

    // Inlined code can't terminate its <script>/<style> early.
    func testInlinedLibrariesCannotCloseTheirElements() throws {
        let inlined = StandaloneLibraries.inlined(for: "$x$\n\n```mermaid\nA\n```")
        let scripts = try NSRegularExpression(pattern: "<script>([\\s\\S]*?)</script>")
            .matches(in: inlined, range: NSRange(inlined.startIndex..., in: inlined))
        XCTAssertEqual(scripts.count, 2, "katex + mermaid, each closed exactly once")
        let lowered = inlined.lowercased()
        XCTAssertFalse(lowered.contains("<!--"))
        XCTAssertEqual(lowered.components(separatedBy: "</script").count - 1, 2)
        XCTAssertEqual(lowered.components(separatedBy: "</style").count - 1, 1)
        // `<script` inside script data could flip the HTML parser into its
        // double-escaped state; flag it if a vendor update introduces one.
        XCTAssertEqual(lowered.components(separatedBy: "<script").count - 1, 2)
    }

    func testScriptAndStyleEscaping() {
        XCTAssertEqual(StandaloneLibraries.scriptSafe("a='</script>';b='</SCRIPT'"), "a='<\\/script>';b='<\\/script'")
        XCTAssertEqual(StandaloneLibraries.scriptSafe("s='<!--';r=/<!--/"), "s='<\\!--';r=/<\\!--/")
        XCTAssertEqual(StandaloneLibraries.styleSafe("a{content:'</style>'}"), "a{content:'\\3c/style>'}")
    }

    // The app page loads libraries lazily — they're never inlined.
    func testAppPageNeverInlinesLibraries() {
        let html = page("$x$\n\n```mermaid\nA-->B\n```")
        XCTAssertFalse(html.contains("KaTeX_Main"))
        XCTAssertLessThan(html.utf8.count, 400_000)
        XCTAssertTrue(html.contains("MarkrawRender.install(marked)"))
    }

    @MainActor
    func testMermaidThemeFollowsDarkness() {
        let dark = HTMLRenderer.page(markdown: "x", themeColors: MarkdownTheme.githubDark.colors, fontSize: 16,
                                     contentMaxWidth: 980, imageMaxWidth: 100, fileDir: "")
        XCTAssertTrue(dark.contains("mermaidTheme: 'dark'"))
        XCTAssertTrue(page("x").contains("mermaidTheme: 'default'"))
    }
}
