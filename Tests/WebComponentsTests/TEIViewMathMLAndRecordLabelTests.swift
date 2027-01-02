import CSSBuilder
import DOMBuilder
import HTMLBuilder
import XCTest
import XMLUtilities
@testable import WebComponents

/// Unit tests for `RecordLabelView`, `TEIView` inline writing axes, and `TEIMathView`:
/// - `RecordLabelView` clash disambiguation and independent
///   title `lang` / `dir` / vertical `writing-mode` isolation.
/// - `TEIView` orthogonal inline `xml:lang` writing-axis switching
///   and single consistent translation language for grouping and HTML attributes.
/// - `TEIMathView` emits root `<math>` presentation attributes (`dir`,
///   `displaystyle`, `mathcolor`, `mathbackground`, `mathsize`, `xml:lang`).
/// - `TEIMathView` accumulates multiple `<menclose>` strike notations
///   into one `background-image` list and nests independent enclosing shapes.
final class TEIViewMathMLAndRecordLabelTests: XCTestCase {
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

  // MARK: - RecordLabelView Isolation & Clash Disambiguation

  func testRecordLabelViewIsolatesTitleLanguageDirectionAndVerticalWritingMode() throws {
    let entries: [RecordLabelView.Entry] = [
      .init(language: "English", title: "bank", type: "Noun", voiceNames: "Author A", homograph: 1),
      .init(language: "English", title: "bank", type: "Noun", voiceNames: "Author A", homograph: 2),
      .init(language: "English", title: "bank", type: "Verb", voiceNames: "", homograph: 0),
    ]
    let metas = RecordLabelView.metas(entries)
    XCTAssertEqual(metas, [["Noun", "Author A", "1"], ["Noun", "Author A", "2"], ["Verb"]])

    let (rtlRoot, _) = try capture {
      RecordLabelView(
        context: "Arabic",
        text: "دار",
        meta: metas[0],
        titleLanguageTag: "ara",
        titleDir: "rtl"
      ).build()
    }
    let rtlTitle = try XCTUnwrap(
      elements(in: rtlRoot).first { attribute("class", of: $0) == "breadcrumb-label-text" })
    XCTAssertEqual(rtlTitle.tag, "bdi")
    XCTAssertEqual(attribute("lang", of: rtlTitle), "ara")
    XCTAssertEqual(attribute("dir", of: rtlTitle), "rtl")

    let (vertRoot, vertCSS) = try capture {
      RecordLabelView(
        context: "Manchu",
        text: "ᠮᠠᠨᠵᡠ",
        meta: ["Noun"],
        titleLanguageTag: "mnc-Mong",
        titleDir: "ltr",
        titleWritingMode: "vertical-lr"
      ).build()
    }
    let vertTitle = try XCTUnwrap(
      elements(in: vertRoot).first { (attribute("class", of: $0) ?? "").contains("record-label-vertical") })
    XCTAssertEqual(attribute("lang", of: vertTitle), "mnc-Mong")
    XCTAssertEqual(attribute("dir", of: vertTitle), "ltr")
    XCTAssertEqual(attribute("data-writing-mode", of: vertTitle), "vertical-lr")
    XCTAssertEqual(attribute("style", of: vertTitle), "writing-mode:vertical-lr")
    XCTAssertTrue(vertCSS.contains("unicode-bidi") && vertCSS.contains("isolate"), vertCSS)
  }

  // MARK: - TEIView Orthogonal Inline Axis Switches & Translation Language Parity

  func testInlineWritingAxisSwitchesAndTranslationLanguageMatchesGrouping() throws {
    let horizontalTEI = #"""
      <TEI><text xml:lang="eng"><body>
        <pb n="1" facs="https://web-tests.invalid/iiif/1"/>
        <p><w>See</w> <foreign xml:lang="mnc-Mong"><w>ᠮᠠᠨᠵᡠ</w></foreign> <w>here</w></p>
      </body></text></TEI>
      """#
    let (hRoot, hCSS) = try capture { TEIView(teiXml: horizontalTEI).build() }
    let mncSpan = try XCTUnwrap(
      elements(in: hRoot).first { attribute("lang", of: $0) == "mnc-Mong" })
    XCTAssertEqual(mncSpan.tag, "bdi")
    XCTAssertEqual(attribute("dir", of: mncSpan), "ltr")
    XCTAssertEqual(attribute("data-inline-writing-mode", of: mncSpan), "vertical-lr")
    XCTAssertNil(
      attribute("data-writing-mode", of: mncSpan),
      "Inline vertical <bdi> must not wear container-level data-writing-mode")
    XCTAssertNil(attribute("data-writing-mode", of: hRoot))
    let renderingLayer = try XCTUnwrap(
      elements(in: hRoot).first { attribute("data-layer", of: $0) == "rendering" })
    XCTAssertFalse(
      elements(in: renderingLayer).contains { attribute("data-writing-mode", of: $0) != nil },
      "Horizontal rendering layer must not contain any descendant with container-level data-writing-mode")
    XCTAssertTrue(hCSS.contains(".tei-lang-span[data-inline-writing-mode='vertical-lr']"), hCSS)
    XCTAssertFalse(hCSS.contains(".tei-lang-span[data-writing-mode"), hCSS)
    XCTAssertFalse(hCSS.contains(":has([data-writing-mode"), hCSS)

    let verticalTEI = #"""
      <TEI><text xml:lang="mnc-Mong"><body>
        <pb n="1" facs="https://web-tests.invalid/iiif/1"/>
        <p><w>ᠮᠠᠨᠵᡠ</w> <foreign xml:lang="lat"><w>pax</w></foreign> <foreign xml:lang="lzh"><w>漢</w></foreign> <foreign xml:lang="ja"><w>和</w></foreign> <foreign xml:lang="en"><w>note</w></foreign></p>
      </body></text></TEI>
      """#
    let (vRoot, vCSS) = try capture { TEIView(teiXml: verticalTEI, writingMode: "vertical-lr").build() }
    for langTag in ["lat", "lzh", "ja", "en"] {
      let span = try XCTUnwrap(
        elements(in: vRoot).first { attribute("lang", of: $0) == langTag },
        "Missing inline span for \(langTag)")
      XCTAssertNil(
        attribute("data-inline-writing-mode", of: span),
        "Dual-axis \(langTag) inside vertical-lr must stay inline without horizontal-tb box")
      XCTAssertNil(attribute("data-writing-mode", of: span))
    }
    XCTAssertFalse(vCSS.contains(".tei-lang-span[data-inline-writing-mode='horizontal-tb']"), vCSS)

    let verticalRLTEI = #"""
      <TEI><text xml:lang="lzh"><body>
        <pb n="1" facs="https://web-tests.invalid/iiif/1"/>
        <p><w>天下</w> <foreign xml:lang="la"><w>pax</w></foreign> <foreign xml:lang="ja"><w>かな</w></foreign></p>
      </body></text></TEI>
      """#
    let (vRLRoot, _) = try capture { TEIView(teiXml: verticalRLTEI, writingMode: "vertical-rl").build() }
    for langTag in ["la", "ja"] {
      let span = try XCTUnwrap(
        elements(in: vRLRoot).first { attribute("lang", of: $0) == langTag },
        "Missing inline span for \(langTag) in vertical-rl")
      XCTAssertNil(attribute("data-inline-writing-mode", of: span))
      XCTAssertNil(attribute("data-writing-mode", of: span))
    }

    // Translation page declares `ara` while wrapper `Translation.language` is `eng`:
    // both outer `.tei-page-translation` attributes and inner grouping must use `ara`.
    let translatedPage = TEIPage(
      label: "1",
      facsimileURL: "https://web-tests.invalid/iiif/1",
      lines: [TEILine(kind: .text, text: "سلام world", runs: [
        TEILine.Run(text: "سلام ", language: "ara"),
        TEILine.Run(text: "world", language: "eng"),
      ])],
      markup: "<p>سلام world</p>",
      documentLanguage: "ara")
    let translation = TEIView.Translation(
      language: "eng",
      pages: ["https://web-tests.invalid/iiif/1": .init(page: translatedPage)])
    let (tRoot, _) = try capture { TEIView(teiXml: horizontalTEI, translation: translation).build() }
    let tLayer = try XCTUnwrap(
      elements(in: tRoot).first { (attribute("class", of: $0) ?? "").contains("tei-page-translation") })
    XCTAssertEqual(attribute("lang", of: tLayer), "ara")
    XCTAssertEqual(attribute("dir", of: tLayer), "rtl")
    let tBdis = elements(in: tLayer).filter { $0.tag == "bdi" }
    XCTAssertEqual(tBdis.count, 1)
    XCTAssertEqual(attribute("lang", of: tBdis[0]), "eng")
    XCTAssertEqual(text(of: tBdis[0]), "world")
  }

  // MARK: - TEIMathView Root Attributes & Combined Enclosures

  func testTEIMathViewEmitsRootAttributesAndCombinesStrikesAndShapes() throws {
    let formula = TEIMath(
      display: true,
      content: [
        .enclose(
          notations: ["horizontalstrike", "verticalstrike", "circle", "box"],
          attributes: [(name: "mathcolor", value: "#aa0000")],
          children: [.token(name: "mi", attributes: [(name: "xml:lang", value: "lat")], runs: [.init(text: "x")])])
      ],
      attributes: [
        "dir": "rtl",
        "displaystyle": "false",
        "mathcolor": "#112233",
        "mathbackground": "#eeeeee",
        "mathsize": "1.2em",
        "xml:lang": "ara",
      ])
    let (root, mathCSS) = try capture { TEIMathView(formula).build() }
    XCTAssertTrue(mathCSS.contains("overflow-y: visible") || mathCSS.contains("overflow-y:visible"), mathCSS)
    XCTAssertFalse(mathCSS.contains("overflow-y: hidden") || mathCSS.contains("overflow-y:hidden"), mathCSS)
    XCTAssertTrue(mathCSS.contains("writing-mode: horizontal-tb") || mathCSS.contains("writing-mode:horizontal-tb"), mathCSS)
    XCTAssertTrue(mathCSS.contains("padding-block: var(--spacing-4)") || mathCSS.contains("padding-block:var(--spacing-4)"), mathCSS)
    XCTAssertTrue(
      mathCSS.contains(".tei-view[data-writing-mode^='vertical'] .tei-math-view[data-display='block']"),
      mathCSS)
    XCTAssertTrue(
      mathCSS.contains(".tei-view .tei-page-translation[data-writing-mode^='vertical'] .tei-math-view[data-display='block']"),
      mathCSS)
    XCTAssertTrue(
      mathCSS.contains(
        ".tei-view[data-writing-mode^='vertical'] .tei-page-translation:not([data-writing-mode^='vertical']) .tei-math-view[data-display='block']"),
      mathCSS)
    XCTAssertTrue(mathCSS.contains("padding-left:") && mathCSS.contains("padding-right:"), mathCSS)
    let mathEl = try XCTUnwrap(elements(in: root).first { $0.tag == "math" })
    XCTAssertEqual(attribute("display", of: mathEl), "block")
    XCTAssertEqual(attribute("dir", of: mathEl), "rtl")
    XCTAssertEqual(attribute("displaystyle", of: mathEl), "false")
    XCTAssertEqual(attribute("mathcolor", of: mathEl), "#112233")
    XCTAssertEqual(attribute("mathbackground", of: mathEl), "#eeeeee")
    XCTAssertEqual(attribute("mathsize", of: mathEl), "1.2em")
    XCTAssertEqual(attribute("xml:lang", of: mathEl), "ara")

    let encloseEl = try XCTUnwrap(
      elements(in: mathEl).first { attribute("class", of: $0) == "tei-math-enclose" })
    XCTAssertEqual(attribute("data-notation", of: encloseEl), "horizontalstrike verticalstrike circle box")
    let styleAttr = try XCTUnwrap(attribute("style", of: encloseEl))
    XCTAssertTrue(styleAttr.contains("to bottom"), styleAttr)
    XCTAssertTrue(styleAttr.contains("to right"), styleAttr)
    XCTAssertTrue(styleAttr.contains(", "), "Multiple strikes must be comma-separated layers: \(styleAttr)")

    let layers = elements(in: encloseEl).filter { attribute("class", of: $0) == "tei-math-enclose-layer" }
    XCTAssertEqual(Set(layers.compactMap { attribute("data-enclose-shape", of: $0) }), ["circle", "box"])

    let miEl = try XCTUnwrap(elements(in: encloseEl).first { $0.tag == "mi" })
    XCTAssertEqual(attribute("xml:lang", of: miEl), "lat")
    XCTAssertEqual(text(of: miEl), "x")
  }

  func testFacsimileHighlightOverrideExcludesMathMLDescendants() throws {
    let tei = #"""
      <TEI><text xml:lang="eng"><body>
        <pb n="1" facs="https://web-tests.invalid/iiif/1"/>
        <p><formula><math xmlns="http://www.w3.org/1998/Math/MathML"><mi>x</mi></math></formula></p>
      </body></text></TEI>
      """#
    let (_, rawCSS) = try capture { TEIView(teiXml: tei).build() }
    XCTAssertTrue(
      rawCSS.contains(".tei-page-text:not([data-reflow='true'] *) .tei-highlight:not(math *) {"),
      rawCSS
    )
    XCTAssertTrue(
      rawCSS.contains(".tei-page-text:not([data-reflow='true'] *) .tei-highlight:not(math *)::before {"),
      rawCSS
    )
    XCTAssertTrue(
      rawCSS.contains(".tei-page-text:not([data-reflow='true'] *) .tei-highlight:not(math *)[data-highlight='title']::before {"),
      rawCSS
    )
    XCTAssertFalse(
      rawCSS.contains(".tei-page-text:not([data-reflow='true'] *) .tei-highlight {"),
      "Facsimile transparent highlight rule must exclude MathML descendants"
    )
  }

  func testTeXViewDisplayModeNeverClipsVertically() throws {
    let (_, texCSS) = try capture { TeXView(#"\frac{a+b}{c+d}"#, displayMode: true).build() }
    let compact = texCSS
      .replacingOccurrences(of: "\n", with: " ")
      .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
      .replacingOccurrences(of: ": ", with: ":")
      .replacingOccurrences(of: "; ", with: ";")
      .replacingOccurrences(of: " {", with: "{")
    let rules = compact.components(separatedBy: "}")

    let blockRule = try XCTUnwrap(rules.first { $0.contains(".tex-view[data-display='block']{") })
    XCTAssertTrue(blockRule.contains("overflow-x:auto"), blockRule)
    XCTAssertTrue(blockRule.contains("overflow-y:visible"), blockRule)
    XCTAssertTrue(blockRule.contains("padding-block:var(--spacing-4)"), blockRule)

    let mathRule = try XCTUnwrap(rules.first { $0.contains(".tex-view math[display='block']{") })
    XCTAssertFalse(mathRule.contains("overflow-x"), mathRule)
    XCTAssertFalse(mathRule.contains("overflow-y"), mathRule)
    XCTAssertFalse(compact.contains("overflow-y:hidden"), compact)
  }
}
