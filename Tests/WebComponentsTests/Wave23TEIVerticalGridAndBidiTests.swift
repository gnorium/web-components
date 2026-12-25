import CSSBuilder
import DOMBuilder
import HTMLBuilder
import WebTypes
import XCTest
import XMLUtilities
@testable import WebComponents

/// Regression tests for Wave 23 WP-23C (Audit #28 Findings #22 and #23):
/// physical 3×3 facsimile page-margin grid stability under vertical writing
/// modes, and inline TEI `xml:lang` `<bdi>` bidi isolation boundaries.
final class Wave23TEIVerticalGridAndBidiTests: XCTestCase {
  private func elements(in node: DOM.Node) -> [DOM.Element] {
    guard let element = node as? DOM.Element else { return [] }
    return [element] + element.children.flatMap { elements(in: $0) }
  }

  private func attribute(_ name: String, of element: DOM.Element) -> String? {
    element.attributes.first { $0.0 == name }?.1
  }

  private func text(of node: DOM.Node) -> String {
    if let text = node as? DOM.Text { return text.content }
    return (node as? DOM.Element)?.children.map { text(of: $0) }.joined() ?? ""
  }

  private func capture(_ build: () -> DOM.Node) throws -> (DOM.Element, String) {
    var node: DOM.Node?
    let sheets = HTMLGlobalStyle.collecting { node = build() }.currentStyleSheets()
    return (try XCTUnwrap(node as? DOM.Element), sheets.map(\.css).joined(separator: "\n"))
  }

  private func compactCSS(_ css: String) -> String {
    css
      .replacingOccurrences(of: "\n", with: " ")
      .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
      .replacingOccurrences(of: ": ", with: ":")
      .replacingOccurrences(of: "; ", with: ";")
      .replacingOccurrences(of: " {", with: "{")
      .replacingOccurrences(of: "{ ", with: "{")
      .replacingOccurrences(of: " }", with: "}")
      .replacingOccurrences(of: ", ", with: ",")
  }

  /// Splits a compacted stylesheet into `(selectors, declarations)` pairs.
  private func cssRules(in compact: String) -> [(selectors: [String], body: String)] {
    compact.components(separatedBy: "}").compactMap { raw in
      let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
      guard let brace = trimmed.firstIndex(of: "{") else { return nil }
      let header = trimmed[..<brace].trimmingCharacters(in: .whitespacesAndNewlines)
      let body = String(trimmed[trimmed.index(after: brace)...]).trimmingCharacters(in: .whitespacesAndNewlines)
      let selectors = header.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
      return (selectors, body)
    }
  }

  // MARK: - Finding #22: Physical Facsimile Grid vs Vertical Writing Mode

  func testVerticalWritingModeScopesInsidePhysicalFacsimileGrid() throws {
    let tei = #"""
      <TEI><teiHeader><encodingDesc><tagsDecl>
        <rendition xml:id="text-block" scheme="css" selector="text">font-size:20px;inline-size:44em;block-size:55.9em;margin:3em</rendition>
      </tagsDecl></encodingDesc></teiHeader>
      <text xml:lang="mnc-Mong"><body>
        <pb n="1" facs="https://web-tests.invalid/iiif/1"/>
        <p>ᠮᠠᠨᠵᡠ<lb/></p>
        <note place="margin-left"><p>Margin<lb/></p></note>
      </body></text></TEI>
      """#
    let (root, rawCSS) = try capture { TEIView(teiXml: tei, writingMode: "vertical-lr").build() }
    XCTAssertEqual(attribute("data-writing-mode", of: root), "vertical-lr")

    let rules = cssRules(in: compactCSS(rawCSS))

    // Root `.tei-view` and `.tei-page-text[data-type-area='true']` must NEVER receive vertical writing-mode.
    for rule in rules where rule.body.contains("writing-mode:vertical-") {
      for sel in rule.selectors {
        XCTAssertNotEqual(sel, ".tei-view[data-writing-mode='vertical-lr']", "Root .tei-view must remain horizontal-tb")
        XCTAssertNotEqual(sel, ".tei-view[data-writing-mode='vertical-rl']", "Root .tei-view must remain horizontal-tb")
        XCTAssertFalse(
          sel.hasSuffix(".tei-page-text[data-type-area='true']"),
          "3x3 facsimile grid container must remain horizontal-tb: \(sel)")
      }
    }

    // Both vertical-lr and vertical-rl are scoped strictly to non-type-area pages,
    // `.tei-text-block`, and `.tei-margin` inside `.tei-page-text[data-type-area='true']`.
    for mode in ["vertical-lr", "vertical-rl"] {
      let rule = try XCTUnwrap(
        rules.first { $0.body.contains("writing-mode:\(mode)") },
        "Missing \(mode) rule")
      XCTAssertEqual(
        Set(rule.selectors),
        [
          ".tei-view[data-writing-mode='\(mode)'] .tei-page-text:not([data-type-area='true'])",
          ".tei-view[data-writing-mode='\(mode)'] .tei-page-text[data-type-area='true'] > .tei-text-block",
          ".tei-view[data-writing-mode='\(mode)'] .tei-page-text[data-type-area='true'] > .tei-margin",
        ])
    }

    // Raw XML, translation layers (including nested `.tei-page-text`), and `.tei-empty` stay horizontal-tb.
    let horizontalRule = try XCTUnwrap(rules.first { $0.body.contains("writing-mode:horizontal-tb") })
    XCTAssertTrue(horizontalRule.selectors.contains(".tei-view[data-writing-mode] .tei-page-raw"))
    XCTAssertTrue(horizontalRule.selectors.contains(".tei-view[data-writing-mode] .tei-page-translation"))
    XCTAssertTrue(horizontalRule.selectors.contains(".tei-view[data-writing-mode] .tei-page-translation .tei-page-text"))
    XCTAssertTrue(horizontalRule.selectors.contains(".tei-view[data-writing-mode] .tei-empty"))

    // 3x3 facsimile grid container uses physical width/min-width/min-height.
    let gridRule = try XCTUnwrap(
      rules.first { $0.selectors == [".tei-view .tei-page-text[data-type-area='true']:not([data-reflow='true'] *)"] })
    XCTAssertTrue(gridRule.body.contains("display:grid"), gridRule.body)
    XCTAssertTrue(gridRule.body.contains("width:max-content"), gridRule.body)
    XCTAssertTrue(gridRule.body.contains("min-width:calc(var(--tei-page-width) * 1em)"), gridRule.body)
    XCTAssertTrue(gridRule.body.contains("min-height:calc(var(--tei-page-height) * 1em)"), gridRule.body)
    XCTAssertFalse(gridRule.body.contains("inline-size"), gridRule.body)
    XCTAssertFalse(gridRule.body.contains("min-inline-size"), gridRule.body)
    XCTAssertFalse(gridRule.body.contains("min-block-size"), gridRule.body)

    // `.tei-text-block` inside the 3x3 grid uses physical width and min-height.
    let textBlockRule = try XCTUnwrap(
      rules.first {
        $0.selectors == [".tei-view .tei-page-text[data-type-area='true']:not([data-reflow='true'] *) > .tei-text-block"]
      })
    XCTAssertTrue(textBlockRule.body.contains("grid-area:type-area"), textBlockRule.body)
    XCTAssertTrue(textBlockRule.body.contains("width:calc(var(--tei-type-area-measure) * 1em)"), textBlockRule.body)
    XCTAssertTrue(textBlockRule.body.contains("min-height:calc(var(--tei-type-area-height) * 1em)"), textBlockRule.body)
    XCTAssertFalse(textBlockRule.body.contains("inline-size"), textBlockRule.body)
    XCTAssertFalse(textBlockRule.body.contains("min-block-size"), textBlockRule.body)
  }

  // MARK: - Finding #23: Inline TEI Language Bidi Isolation

  func testInlineForeignPhraseAndPunctuationShareOneBdiBoundary() throws {
    let tei = #"""
      <TEI><text xml:lang="eng"><body>
        <pb n="1" facs="https://web-tests.invalid/iiif/1"/>
        <p><w>See</w> <foreign xml:lang="ara"><w>سلام</w><pc>!</pc></foreign> <w>and</w> <foreign xml:lang="heb"><w xml:lang="">back</w></foreign></p>
      </body></text></TEI>
      """#
    let root = TEIView(teiXml: tei, glossURL: "/gloss").build()
    let all = elements(in: root)
    let bdis = all.filter { $0.tag == "bdi" }
    XCTAssertEqual(bdis.count, 1, "Only the Arabic span should emit a <bdi> isolation boundary")

    let araBdi = try XCTUnwrap(bdis.first)
    XCTAssertEqual(attribute("class", of: araBdi), "tei-lang-span")
    XCTAssertEqual(attribute("lang", of: araBdi), "ara")
    XCTAssertEqual(attribute("dir", of: araBdi), "auto")
    XCTAssertEqual(text(of: araBdi), "سلام!")

    // Word-level gloss controls remain intact inside the single <bdi>.
    let araWord = try XCTUnwrap(
      elements(in: araBdi).first { (attribute("class", of: $0) ?? "").contains("tei-word") })
    XCTAssertEqual(text(of: araWord), "سلام")
    XCTAssertEqual(attribute("role", of: araWord), "button")
    XCTAssertEqual(attribute("data-line", of: araWord), "1")
    XCTAssertEqual(attribute("data-word", of: araWord), "2")

    // Baseline English runs (including reset `back`) emit no <bdi>.
    let renderingLayer = try XCTUnwrap(all.first { attribute("data-layer", of: $0) == "rendering" })
    XCTAssertEqual(text(of: renderingLayer), "See سلام! and back")
  }

  func testCachedParsedPagesAndTranslationLayerRespectBaselineLanguage() throws {
    let tei = #"""
      <TEI>
        <teiHeader><profileDesc><langUsage><language ident="eng"/></langUsage></profileDesc></teiHeader>
        <text><body>
          <pb n="1" facs="https://web-tests.invalid/iiif/1"/>
          <p>See <foreign xml:lang="ara">مرحبا!</foreign> <seg xml:lang="ENG">here</seg></p>
        </body></text>
      </TEI>
      """#
    let parsed = TEIRenderer.pages(in: tei)
    // Simulate a cached page window where `teiXml` is empty and only `parsedPages` are supplied.
    let cachedRoot = TEIView(teiXml: "", parsedPages: parsed).build()
    let cachedBdis = elements(in: cachedRoot).filter { $0.tag == "bdi" }
    XCTAssertEqual(cachedBdis.count, 1)
    XCTAssertEqual(attribute("lang", of: cachedBdis[0]), "ara")
    XCTAssertEqual(text(of: cachedBdis[0]), "مرحبا!")

    // Translation layer compares runs against the translation's own baseline language.
    let arabicSource = #"""
      <TEI><text xml:lang="ara"><body>
        <pb n="1" facs="https://web-tests.invalid/iiif/1"/>
        <p>مرحبا</p>
      </body></text></TEI>
      """#
    let englishTranslationXml = #"""
      <TEI><text xml:lang="eng"><body>
        <pb n="1" facs="https://web-tests.invalid/iiif/1"/>
        <p>Hello <foreign xml:lang="ara">سلام!</foreign></p>
      </body></text></TEI>
      """#
    let translatedPage = try XCTUnwrap(TEIRenderer.pages(in: englishTranslationXml).first)
    let service = TEIView.serviceID(ofFacsimile: "https://web-tests.invalid/iiif/1")
    let translation = TEIView.Translation(
      language: "eng", pages: [service: .init(page: translatedPage)])
    let withTranslation = TEIView(teiXml: arabicSource, translation: translation).build()
    let translationLayer = try XCTUnwrap(
      elements(in: withTranslation).first { attribute("data-layer", of: $0) == "translated-rendering" })
    let translationBdis = elements(in: translationLayer).filter { $0.tag == "bdi" }
    XCTAssertEqual(translationBdis.count, 1)
    XCTAssertEqual(attribute("lang", of: translationBdis[0]), "ara")
    XCTAssertEqual(attribute("dir", of: translationBdis[0]), "auto")
    XCTAssertEqual(text(of: translationBdis[0]), "سلام!")
  }

  func testHighlightsAndEscapedLangAttributeStaySafe() throws {
    let tei = #"""
      <TEI><text xml:lang="eng"><body>
        <pb n="1" facs="https://web-tests.invalid/iiif/1"/>
        <p>See <foreign xml:lang="ara">مرحبا!</foreign></p>
      </body></text></TEI>
      """#
    let service = TEIView.serviceID(ofFacsimile: "https://web-tests.invalid/iiif/1")
    let highlighted = TEIView(
      teiXml: tei, highlights: [service: [TEIHighlight(0..<10, kind: .sentence)]]).build()
    let marks = elements(in: highlighted).filter { $0.tag == "mark" }
    XCTAssertEqual(marks.count, 1)
    let markBdis = elements(in: marks[0]).filter { $0.tag == "bdi" }
    XCTAssertEqual(markBdis.count, 1)
    XCTAssertEqual(attribute("lang", of: markBdis[0]), "ara")
    XCTAssertEqual(text(of: markBdis[0]), "مرحبا!")

    // Adversarial xml:lang attribute is escaped on HTML serialization.
    let adversarial = #"""
      <TEI><text xml:lang="eng"><body>
        <pb n="1" facs="https://web-tests.invalid/iiif/1"/>
        <p><foreign xml:lang="ara&quot;&gt;&lt;script&gt;">سلام</foreign></p>
      </body></text></TEI>
      """#
    let html = TEIView(teiXml: adversarial).build().render()
    XCTAssertFalse(html.contains("<script>"), html)
    XCTAssertTrue(html.contains("<bdi class=\"tei-lang-span\" lang=\"ara&quot;&gt;&lt;script&gt;\" dir=\"auto\">"), html)
  }
}
