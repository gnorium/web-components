import CSSBuilder
import DOMBuilder
import HTMLBuilder
import XCTest
import XMLUtilities
@testable import WebComponents

/// Wave 54 `WP-54B` unit tests for `WebComponents`:
/// - `F06` / `F51`: `RecordLabelView` clash disambiguation and independent
///   title `lang` / `dir` / vertical `writing-mode` isolation.
/// - `F61`: `TEIView` orthogonal inline `xml:lang` writing-axis switching
///   and single consistent translation language for grouping and HTML attributes.
/// - `F87`: `TEIMathView` emits root `<math>` presentation attributes (`dir`,
///   `displaystyle`, `mathcolor`, `mathbackground`, `mathsize`, `xml:lang`).
/// - `F88`: `TEIMathView` accumulates multiple `<menclose>` strike notations
///   into one `background-image` list and nests independent enclosing shapes.
final class Wave54TEIViewMathMLAndRecordLabelTests: XCTestCase {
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

  // MARK: - F06 & F51: RecordLabelView Isolation & Clash Disambiguation

  func testF06AndF51RecordLabelViewIsolatesTitleLanguageDirectionAndVerticalWritingMode() throws {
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

  // MARK: - F61: TEIView Orthogonal Inline Axis Switches & Translation Language Parity

  func testF61InlineWritingAxisSwitchesAndTranslationLanguageMatchesGrouping() throws {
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
    XCTAssertEqual(attribute("data-writing-mode", of: mncSpan), "vertical-lr")
    XCTAssertTrue(hCSS.contains(".tei-lang-span[data-writing-mode='vertical-lr']"), hCSS)

    let verticalTEI = #"""
      <TEI><text xml:lang="mnc-Mong"><body>
        <pb n="1" facs="https://web-tests.invalid/iiif/1"/>
        <p><w>ᠮᠠᠨᠵᡠ</w> <foreign xml:lang="lat"><w>pax</w></foreign></p>
      </body></text></TEI>
      """#
    let (vRoot, _) = try capture { TEIView(teiXml: verticalTEI, writingMode: "vertical-lr").build() }
    let latSpan = try XCTUnwrap(
      elements(in: vRoot).first { attribute("lang", of: $0) == "lat" })
    XCTAssertEqual(attribute("data-writing-mode", of: latSpan), "horizontal-tb")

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

  // MARK: - F87 & F88: TEIMathView Root Attributes & Combined Enclosures

  func testF87AndF88TEIMathViewEmitsRootAttributesAndCombinesStrikesAndShapes() throws {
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
    let (root, _) = try capture { TEIMathView(formula).build() }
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
}
