import DOMBuilder
import DesignTokens
import HTMLBuilder
import WebTypes
import XCTest
import XMLUtilities
@testable import WebComponents

/// The printed page's furniture as TEI encodes it (user, 2026-10-13): a
/// contents leader, a printed rule, a boxed block, footnote columns.
final class TEIPrintedLayoutTests: XCTestCase {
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

  private func classed(_ name: String, in nodes: [DOM.Element]) -> [DOM.Element] {
    nodes.filter { (attribute("class", of: $0) ?? "").split(separator: " ").contains { $0 == name } }
  }

  private func view(_ body: String) -> [DOM.Element] {
    elements(
      in: TEIView(teiXml: #"<TEI><text><body><pb n="1" facs="https://web-tests.invalid/iiif/1"/>\#(body)</body></text></TEI>"#)
        .build())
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
  }

  /// A figure the page sets by its zone (user, 2026-10-30: a board's crest, on a page with no body type) is
  /// drawn at its setting as a figure the page places is: its size, its place across and its place down, on
  /// its leaf (no main text: set in its leaf whatever its work declares, xml-utilities b810177; 38 em over
  /// the leaf's 800 px, so 80 px is 3.8 em).
  func testAFigureSetByItsZoneIsDrawnAtItsPlace() throws {
    let a = "https://web-tests.invalid/iiif/1/full/max/0/default.jpg"
    let document = #"<TEI xmlns="http://www.tei-c.org/ns/1.0"><teiHeader><encodingDesc><tagsDecl>"#
      + #"<rendition xml:id="text-block" scheme="css" selector="text">font-size:20px;inline-size:44em;block-size:55.9em;margin:3em</rendition>"#
      + "</tagsDecl></encodingDesc></teiHeader>"
      + #"<facsimile><surface n="1" ulx="0" uly="0" lrx="1000" lry="1000"><graphic url="\#(a)" width="1000px" height="1300px"/>"#
      + #"<zone xml:id="textblock" type="textblock" points="420,240 620,240 620,440 420,440"/><zone type="leaf" points="100,80 900,80 900,920 100,920"/>"#
      + #"<zone xml:id="z1" ulx="500" uly="300" lrx="580" lry="400"/></surface></facsimile>"#
      + ##"<text><body><pb n="1" facs="\##(a)"/><figure facs="#z1"><graphic url="/calibration-figures/z1.svg?image=x" mimeType="image/svg+xml"/></figure></body></text></TEI>"##
    let nodes = elements(in: TEIView(teiXml: document).build())
    let figure = try XCTUnwrap(classed("tei-figure", in: nodes).first)
    XCTAssertEqual(attribute("data-placed", of: figure), "true")
    let svg = try XCTUnwrap(elements(in: figure).first { $0.tag == "svg" })
    XCTAssertEqual(attribute("preserveAspectRatio", of: svg), "none")
    XCTAssertEqual(
      attribute("style", of: figure),
      "inline-size:3.8em;block-size:6.175em;margin-inline-start:19em;margin-block-start:13.585em;")
  }

  /// A figure's drawing is used from the file its graphic names, in the page's ink from the first frame
  /// (user, 2026-10-31: an image of it painted the gilt black until the client inlined it), never its paths
  /// in the page. Unplaced drawings preserve their natural aspect ratio (`xMidYMid meet`).
  func testAFiguresDrawingIsUsedFromItsFile() throws {
    let url = "/mission-control/calibration-figures/z1.svg?image=x"
    let nodes = view(##"<figure facs="#z1"><graphic url="\##(url)" mimeType="image/svg+xml"/></figure>"##)
    let holder = try XCTUnwrap(classed("tei-figure-drawing", in: nodes).first)
    let svg = try XCTUnwrap(elements(in: holder).first { $0.tag == "svg" })
    let use = try XCTUnwrap(elements(in: svg).first { $0.tag == "use" })
    XCTAssertEqual(attribute("href", of: use), url + "#figure")
    XCTAssertEqual(attribute("preserveAspectRatio", of: svg), "xMidYMid meet")
    XCTAssertFalse(elements(in: holder).contains { $0.tag == "img" || $0.tag == "path" })
  }

  /// Hamlet Q1's front cover as filed (dev, 2026-10-30): no main text, no body type, no work type area. The page
  /// is set in its leaf (`TEIPage.leafTypeArea`), its gilt lettering and its crest drawn at their zones' places
  /// and sizes; without it, its lettering ran at the top left and its crest at its drawing's pixels.
  func testACoverWithNoTypeOfItsOwnIsDrawnOnItsLeaf() throws {
    let frame = "https://cdm16003.contentdm.oclc.org/iiif/2/p15150coll3:1360"
    let document = #"<TEI xmlns="http://www.tei-c.org/ns/1.0"><facsimile><surface n="Front cover" ulx="0" uly="0" lrx="1000" lry="1000">"#
      + #"<graphic url="\#(frame)/full/max/0/default.jpg" width="6120px" height="6630px"/>"#
      + #"<zone xml:id="textblock" type="textblock" points="422.53,239.73 623.51,238 625.51,435.87 424.53,437.6"/>"#
      + #"<zone type="leaf" points="144.93,54 891.01,54 891.01,946 144.93,946"/>"#
      + #"<zone xml:id="z-L2" ulx="422" uly="238" lrx="624" lry="259"/><zone xml:id="z-fig-1" type="figure" ulx="515" uly="348" lrx="548" lry="395"/>"#
      + ##"</surface></facsimile><text><body><pb n="Front cover" facs="\##(frame)" rend="color(yellow)"/><lb facs="#z-L2"/><note type="binding" subtype="copy">HAMLET</note>"##
      + ##"<figure facs="#z-fig-1"><graphic url="/calibration-figures/z-fig-1.svg?image=x" mimeType="image/svg+xml"/></figure></body></text></TEI>"##
    let nodes = elements(in: TEIView(teiXml: document).build())
    let page = try XCTUnwrap(classed("tei-page-text", in: nodes).first)
    XCTAssertEqual(attribute("data-type-area", of: page), "true")
    XCTAssertTrue((attribute("style", of: page) ?? "").contains("--tei-type-area-measure: 38;"))
    let lettering = try XCTUnwrap(
      classed("tei-block", in: nodes).first { text(of: $0).contains("HAMLET") }.flatMap { attribute("style", of: $0) })
    XCTAssertTrue(lettering.contains("text-align:center;font-size:"), lettering)
    XCTAssertTrue(lettering.contains("margin-inline-start:"), lettering)
    let figure = try XCTUnwrap(classed("tei-figure", in: nodes).first)
    XCTAssertEqual(attribute("data-placed", of: figure), "true")
  }

  func testContentsTitleDotsAreALeader() throws {
    let nodes = view(
      #"<table type="contents"><row><cell><p>Preface <pc style="letter-spacing:1.2em">.\#u{2002}.\#u{2002}.\#u{2002}.</pc><lb/></p></cell><cell><p>vii<lb/></p></cell></row></table>"#)
    let leader = try XCTUnwrap(classed("tei-leader", in: nodes).first)
    // Its dots at their printed pitch: the run's own setting, set past its end by the space CSS leaves after
    // its last dot (`TEIRendition.css`).
    XCTAssertTrue(
      elements(in: leader).contains { attribute("style", of: $0) == "letter-spacing:1.2em;margin-inline-end:-1.2em;" })
    // Exactly the printed dots, as the TEI has them, and nothing drawn besides.
    XCTAssertEqual(text(of: leader).filter { $0 == "." }.count, 4)
    XCTAssertNil(attribute("data-leader", of: leader))
    // The page reference's cell draws no leader.
    XCTAssertEqual(classed("tei-line-leadered", in: nodes).count, 1)
  }

  func testRuleBoxAndFootnoteColumns() throws {
    let nodes = view(
      #"<p>A<lb/></p><milestone unit="section" rend="rule" style="inline-size:10em"/><note type="binding" subtype="edition" style="border-style:solid;padding:1em"><p>Gift<lb/></p></note><note place="foot" rend="align(justify)" style="column-gap:2em"><cb/>One<lb/>two<lb/><cb/>Three<lb/></note>"#)
    let rule = try XCTUnwrap(classed("tei-rule", in: nodes).first)
    XCTAssertEqual(attribute("style", of: rule), "inline-size:10em;")
    let box = try XCTUnwrap(classed("tei-box", in: nodes).first)
    XCTAssertEqual(attribute("style", of: box), "border-style:solid;padding:1em;")
    let columns = try XCTUnwrap(classed("tei-columns", in: nodes).first)
    XCTAssertEqual(attribute("data-tei-column-group", of: columns), "1")
    XCTAssertEqual(attribute("style", of: columns), "--tei-column-gap:2em;")
    let notes = classed("tei-line-note", in: nodes)
    XCTAssertEqual(notes.compactMap { attribute("data-rend", of: $0) }.last, "align(justify) css:column-gap=2em")
  }

  /// A run on a ground of its own (user, 2026-10-25: a shaded box, gnorium-python `base_tei.fills`) is a
  /// box drawing that ground as encoded, in every theme; the page's ground is never drawn, and an ink is
  /// its name's color with no theme's fallback.
  func testAFilledRunDrawsItsGroundAsEncoded() throws {
    let nodes = view(
      #"<ab style="background-color:#d7e4f3;padding:1em"><lb/>Boxed<lb/>lines</ab><ab><lb/>After</ab>"#)
    let box = try XCTUnwrap(classed("tei-box", in: nodes).first)
    XCTAssertEqual(attribute("style", of: box), "background-color:#d7e4f3;padding:1em;")
    XCTAssertEqual(classed("tei-box", in: nodes).count, 1)
    XCTAssertTrue(text(of: box).contains("Boxed") && !text(of: box).contains("After"))
    // The page's own pair (its <pb>'s renditions) is the theme's: its lines carry no color; another ink is
    // drawn as encoded.
    let inverted = view(
      ##"<ab><lb/>White type</ab><ab rend="color(yellow)"><lb/>Gilt</ab>"##)
    let inked = inverted.filter { (attribute("data-rend", of: $0) ?? "").contains("color(") }
    XCTAssertFalse(inked.isEmpty)
    XCTAssertTrue(inked.allSatisfy { text(of: $0).contains("Gilt") && !text(of: $0).contains("White") })
    XCTAssertEqual(TEIView.inks.count, TEIRenderer.inks.count)
    XCTAssertEqual(Set(TEIView.inks.map(\.name)), Set(TEIRenderer.inks))
  }

  /// A copy's binding lettering is set in the reading in its page's ink (user, 2026-10-30: Hamlet Q1's
  /// front cover, gilt on a board): the page's <pb> ink on its text, unless black or white, the theme's; an
  /// owner's mark stays on the scan.
  func testABoardsLetteringIsSetInItsPagesInk() throws {
    func page(_ rend: String) -> [DOM.Element] {
      elements(
        in: TEIView(
          teiXml: #"<TEI><text><body><pb n="Front cover" facs="https://web-tests.invalid/iiif/1" rend="\#(rend)"/>"#
            + #"<lb/><note type="binding" subtype="copy">HAMLET</note><note type="provenance"><lb/>Ex libris</note></body></text></TEI>"#
        ).build())
    }
    let cover = page("color(yellow)")
    let text = try XCTUnwrap(classed("tei-page-text", in: cover).first { attribute("data-layer", of: $0) == "rendering" })
    XCTAssertEqual(attribute("data-ink", of: text), "yellow")
    XCTAssertTrue(self.text(of: text).contains("HAMLET"))
    XCTAssertFalse(self.text(of: text).contains("Ex libris"))
    let black = try XCTUnwrap(classed("tei-page-text", in: page("color(black)")).first)
    XCTAssertEqual(attribute("data-ink", of: black), "")
  }

  /// A page with no main text sets its lines by their zones as its figures (user, 2026-10-30: Hamlet Q1's
  /// front cover): each line drawn at its box and its place, its text centered in it, in the page's ink on
  /// the theme's background; its black board is never drawn (user, 2026-10-30: no ground is).
  func testABoardsLinesStandAtTheirPlaces() throws {
    let a = "https://web-tests.invalid/iiif/1/full/max/0/default.jpg"
    let document = #"<TEI xmlns="http://www.tei-c.org/ns/1.0"><teiHeader><encodingDesc><tagsDecl>"#
      + #"<rendition xml:id="text-block" scheme="css" selector="text">font-size:20px;inline-size:44em;block-size:55.9em;margin:3em</rendition>"#
      + "</tagsDecl></encodingDesc></teiHeader>"
      + #"<facsimile><surface n="1" ulx="0" uly="0" lrx="1000" lry="1000"><graphic url="\#(a)" width="1000px" height="1300px"/>"#
      + #"<zone xml:id="textblock" type="textblock" points="420,240 620,240 620,440 420,440"/>"#
      + #"<zone type="leaf" points="100,80 900,80 900,920 100,920"/>"#
      + #"<zone xml:id="z-L1" ulx="400" uly="200" lrx="600" lry="220"/>"#
      + #"<zone xml:id="z-L2" ulx="450" uly="500" lrx="550" lry="520"/></surface></facsimile>"#
      + ##"<text><body><pb n="Front cover" facs="\##(a)" rend="color(yellow)"/>"##
      + ##"<lb facs="#z-L1"/><note type="binding" subtype="copy">HAMLET</note>"##
      + ##"<lb facs="#z-L2"/><note type="binding" subtype="copy">LONDON 1603</note></body></text></TEI>"##
    let nodes = elements(in: TEIView(teiXml: document).build())
    let page = try XCTUnwrap(classed("tei-page-text", in: nodes).first { attribute("data-layer", of: $0) == "rendering" })
    XCTAssertEqual(attribute("data-ink", of: page), "yellow")
    XCTAssertNil(attribute("data-ground", of: page))
    let lines = classed("tei-line", in: elements(in: page)).filter { ["HAMLET", "LONDON 1603"].contains(text(of: $0)) }
    let styles = lines.map { attribute("style", of: $0) ?? "" }
      + classed("tei-block", in: elements(in: page)).map { attribute("style", of: $0) ?? "" }
    XCTAssertEqual(lines.count, 2)
    // Each stands at its own box and place on its leaf (no main text: set in its leaf whatever its work
    // declares, xml-utilities b810177; 38 em over the leaf's 800 px), centered in it, wherever the style lands
    // (line or its block); each a line of capitals at its ink's size, 1.7297 em (its 1.235 em box its cap
    // height), its box and place in that em: HAMLET 9.5 em wide 14.25 em in, LONDON 1603 4.75 em wide
    // 16.625 em in.
    XCTAssertTrue(styles.contains { $0.contains("margin-inline-start:8.2385em") && $0.contains("inline-size:5.4923em") })
    XCTAssertTrue(styles.contains { $0.contains("margin-inline-start:9.6115em") && $0.contains("inline-size:2.7462em") })
    XCTAssertTrue(styles.filter { $0.contains("margin-inline-start") }.allSatisfy { $0.contains("font-size:1.7297em") })
    XCTAssertTrue(styles.filter { $0.contains("margin-inline-start") }.allSatisfy { $0.contains("text-align:center") })
  }

  func testAParagraphRunOnToTheNextPageNamesItsPart() throws {
    let nodes = view(
      #"<p rend="align(justify)">Whole<lb/>here.<lb/></p><p rend="align(justify)" part="I">Runs<lb/>on<lb/></p>"#)
    let blocks = classed("tei-block", in: nodes)
    XCTAssertEqual(blocks.compactMap { attribute("data-part", of: $0) }, ["", "I"])
  }

  /// A footnote's indent is its first line's only: the block a column
  /// break falls inside runs on into the next column (user, 2026-10-13).
  func testAColumnBreakInsideABlockRunsItOn() throws {
    let nodes = view(#"<note place="foot" style="text-indent:1em;column-gap:2em"><cb/>One<lb/>two<lb/><cb/>three<lb/></note>"#)
    let blocks = classed("tei-block", in: nodes)
    XCTAssertEqual(blocks.compactMap { attribute("data-part", of: $0) }, ["I", "F"])
  }

  /// A horizontal `<space/>` is a gap in its line as wide as it says, a
  /// decimal too; the page still renders (user, 2026-10-13).
  func testHorizontalSpaceIsAGapThatWide() throws {
    let nodes = view(
      #"<p>a<space dim="horizontal" quantity="1.5"/>b<space quantity="0.68" unit="em"/>c<lb/></p>"#)
    let gaps = classed("tei-run-space", in: nodes)
    XCTAssertEqual(
      gaps.compactMap { attribute("style", of: $0) },
      ["inline-size: calc(1.5 * var(--tei-space-char, 1ch));", "inline-size: 0.68em;"])
    XCTAssertEqual(gaps.map { text(of: $0) }, [" ", " "])
    let layer = try XCTUnwrap(nodes.first { attribute("data-layer", of: $0) == "rendering" })
    XCTAssertEqual(text(of: layer).filter { !$0.isWhitespace }, "abc")
  }

  /// A space's character is as wide as the header declares the print's quads (the tuning's fitted width,
  /// gnorium-python `scale.space_rendition`): the page's layer carries it; with none declared, a `ch`.
  func testASpacesCharacterIsTheWidthTheHeaderDeclares() throws {
    // As a header's declarations are read (`TEIRendition.declarations`).
    let declared = TEIRendition.declarations(
      of: #"<TEI><teiHeader><encodingDesc><tagsDecl><rendition xml:id="space-char" scheme="css">inline-size:0.4452em</rendition></tagsDecl></encodingDesc></teiHeader></TEI>"#)
    XCTAssertEqual(TEIView.spaceCharacter(in: declared), "0.4452em")
    XCTAssertNil(TEIView.spaceCharacter(in: [:]))
    XCTAssertNil(TEIView.spaceCharacter(in: ["space-char": "css:inline-size=12px"]))
    XCTAssertEqual(TEIView.pageTextStyle(typeArea: nil, renditions: declared), "--tei-space-char: 0.4452em")
    XCTAssertEqual(TEIView.pageTextStyle(typeArea: nil, renditions: [:]), "")
  }

  /// A page in its work's type area (user, 2026-10-14): its main text in the
  /// type area, its marginalia outside it on their sides, the page's type area,
  /// margin and size in the body type's em on the page's layer.
  func testMarginaliaAreSetOutsideTheTypeAreaOnTheirSides() throws {
    let document = """
      <TEI><teiHeader><encodingDesc><tagsDecl><rendition xml:id="text-block" scheme="css" selector="text">\
      font-size:20px;inline-size:44em;block-size:55.9em;margin:3em</rendition></tagsDecl></encodingDesc></teiHeader>\
      <facsimile><surface n="1" ulx="0" uly="0" lrx="1000" lry="1000">\
      <graphic url="https://web-tests.invalid/iiif/1"/>\
      <zone xml:id="z-L1" ulx="120" uly="80" lrx="320" lry="110"/></surface></facsimile>\
      <text><body><pb n="1" facs="https://web-tests.invalid/iiif/1"/>\
      <lb facs="#z-L1"/><note type="provenance">69304</note>\
      <note place="top margin-left" style="margin-block-end:2em"><p>Ref PE 1580<lb/></p></note>\
      <p>Main text<lb/></p>\
      <note place="margin-left" style="margin-inline-end:1em"><p>Gloss<lb/></p></note>\
      <note type="binding" subtype="issue" place="bottom"><p>Stamp<lb/></p></note></body></text></TEI>
      """
    let nodes = elements(in: TEIView(teiXml: document).build())
    let page = try XCTUnwrap(classed("tei-page", in: nodes).first)
    XCTAssertEqual(attribute("data-element-zones", of: page), "1:120,80 320,80 320,110 120,110")
    let layer = try XCTUnwrap(nodes.first { attribute("data-layer", of: $0) == "rendering" })
    XCTAssertEqual(attribute("data-type-area", of: layer), "true")
    XCTAssertEqual(
      attribute("style", of: layer),
      "--tei-type-area-measure: 44; --tei-type-area-height: 55.9; --tei-type-area-head: 3; --tei-type-area-foot: 3; --tei-type-area-left: 3; --tei-type-area-right: 3; --tei-page-width: 0; --tei-page-height: 0")
    let textBlock = try XCTUnwrap(classed("tei-text-block", in: nodes).first)
    XCTAssertEqual(text(of: textBlock).trimmingCharacters(in: .whitespacesAndNewlines), "Main text")
    let margins = classed("tei-margin", in: nodes)
    XCTAssertEqual(margins.compactMap { attribute("data-place", of: $0) }, ["top-left", "margin-left", "bottom"])
    XCTAssertEqual(margins.map { text(of: $0).trimmingCharacters(in: .whitespacesAndNewlines) }, ["Ref PE 1580", "Gloss", "Stamp"])
  }

  /// A blank leaf is the empty page it is (user, 2026-10-29, repeated
  /// 2026-10-30): its `<gap reason="blank"/>` stays in its TEI, and the
  /// trace draws no mark, at no place, on a page of its measured size.
  func testABlankLeafIsAnEmptyPage() throws {
    let document = """
      <TEI><teiHeader><encodingDesc><tagsDecl><rendition xml:id="text-block" scheme="css" selector="text">\
      font-size:20px;inline-size:44em;block-size:55.9em;margin:3em</rendition></tagsDecl></encodingDesc></teiHeader>\
      <text><body><pb n="Front flyleaf" facs="https://web-tests.invalid/iiif/1"/>\
      <gap reason="blank" style="margin-inline-start:7em"/></body></text></TEI>
      """
    let nodes = elements(in: TEIView(teiXml: document).build())
    let layer = try XCTUnwrap(nodes.first { attribute("data-layer", of: $0) == "rendering" })
    XCTAssertEqual(attribute("data-type-area", of: layer), "true")
    XCTAssertEqual(text(of: layer).trimmingCharacters(in: .whitespacesAndNewlines), "")
    XCTAssertTrue(classed("tei-line-gap", in: nodes).isEmpty)
    // Nor on a page with no type area, nor for a gap of any other reason (user, repeated 2026-10-30): the
    // reason is kept, never drawn.
    for reason in ["blank", "illegible", ""] {
      let withoutTypeArea = view(#"<gap reason="\#(reason)"/>"#)
      let gaps = classed("tei-line-gap", in: withoutTypeArea)
      XCTAssertEqual(gaps.map { text(of: $0) }, [""])
      XCTAssertEqual(gaps.map { attribute("data-reason", of: $0) }, [reason])
      XCTAssertEqual(gaps.map { attribute("aria-hidden", of: $0) }, ["true"])
    }
  }

  /// Lines the print sets on one row (gnorium-python `base_tei._rows`) are one row, each at its own place
  /// on it: a catchword on its signature's row, never stacked under it (Hamlet Q1), each piece over the
  /// whole row's measure; a turnover on the row of the line beside it.
  func testLinesSetOnOneRowAreOneRowEachAtItsPlace() throws {
    let nodes = view(
      ##"<ab><lb facs="#z-L21"/>But who must lie in it?<seg facs="#z-L22" rend="align(left)" style="margin-inline-start:24.25rem">(sir.</seg><lb facs="#z-L23"/>If I should say</ab><lb facs="#z-L38"/><fw type="sig" rend="align(left)" style="margin-inline-start:18rem">C</fw><fw type="catch" facs="#z-L39" rend="align(left)" style="margin-inline-start:23.75rem">Ham.</fw>"##)
    let furniture = try XCTUnwrap(classed("tei-forme-row", in: nodes).first)
    XCTAssertEqual(text(of: furniture), "CHam.")
    let pieces = classed("tei-forme-row-start", in: elements(in: furniture))
    XCTAssertEqual(pieces.count, 2)
    XCTAssertEqual(
      classed("tei-line-forme", in: elements(in: furniture)).compactMap { attribute("style", of: $0) },
      ["margin-inline-start:18em;", "margin-inline-start:23.75em;"])
    let row = try XCTUnwrap(classed("tei-row", in: nodes).first)
    let lines = classed("tei-line", in: elements(in: row))
    XCTAssertEqual(lines.map { text(of: $0) }, ["But who must lie in it?", "(sir."])
    XCTAssertEqual(attribute("style", of: lines[1]), "margin-inline-start:24.25rem;")
    XCTAssertFalse(text(of: row).contains("If I should say"))
  }

  /// A ligature as typeset (user, 2026-10-31): its run carries `ligature`, which the view draws with the
  /// face's ligature; one Unicode encodes is drawn, and so copied, as its presentation form.
  func testALigatureIsARunOfItsPlainLettersMarkedLigature() throws {
    let nodes = view(##"<ab><lb/>Mo<g ref="#slongt">ſt</g> <g ref="#slong">ſ</g>o a<g ref="#ct">ct</g> <g ref="#fi">fi</g>re</ab>"##)
    let runs = classed("tei-run", in: nodes)
    let ligatures = runs.filter { (attribute("data-rend", of: $0) ?? "").split(separator: " ").contains("ligature") }
    // Drawn and copied as Unicode's presentation form where it has one (ﬅ, ﬁ), as the letters where not (ct).
    XCTAssertEqual(ligatures.map { text(of: $0) }, ["\u{FB05}", "ct", "\u{FB01}"])
    XCTAssertEqual(classed("tei-line", in: nodes).map { text(of: $0) }, ["Mo\u{FB05} ſo act \u{FB01}re"])
  }

  func testFrontCoverWithEnclosingBorderAndMarkCopyBindingRendersAllSixInOneSection() throws {
    let frame = "https://cdm16003.contentdm.oclc.org/iiif/2/p15150coll3:1360"
    let document = ##"<TEI xmlns="http://www.tei-c.org/ns/1.0"><teiHeader><encodingDesc><tagsDecl>"##
      + ##"<rendition xml:id="mark-copy-binding" scheme="css">text-align:left;margin-inline-start:19.7384rem</rendition>"##
      + ##"</tagsDecl></encodingDesc></teiHeader>"##
      + ##"<facsimile><surface n="Front cover" ulx="0" uly="0" lrx="1000" lry="1000"><graphic url="\##(frame)/full/max/0/default.jpg" width="6120px" height="6630px"/>"##
      + ##"<zone xml:id="textblock" type="textblock" points="422.53,239.73 623.51,238 625.51,435.87 424.53,437.6"/>"##
      + ##"<zone type="leaf" points="144.93,54 891.01,54 891.01,946 144.93,946"/>"##
      + ##"<zone xml:id="z-fig-2" type="figure" ulx="150" uly="60" lrx="885" lry="940"/>"##
      + ##"<zone xml:id="z-L2" ulx="422" uly="238" lrx="624" lry="259"/>"##
      + ##"<zone xml:id="z-L3" ulx="435" uly="303" lrx="610" lry="319"/>"##
      + ##"<zone xml:id="z-fig-3" type="figure" ulx="480" uly="335" lrx="560" lry="339"/>"##
      + ##"<zone xml:id="z-fig-1" type="figure" ulx="515" uly="348" lrx="548" lry="395"/>"##
      + ##"<zone xml:id="z-L6" ulx="478" uly="427" lrx="585" lry="438"/></surface></facsimile>"##
      + ##"<text><body><pb n="Front cover" facs="\##(frame)" rend="color(yellow)"/>"##
      + ##"<figure facs="#z-fig-2"><graphic url="/mission-control/calibration-figures/z-fig-2.svg" mimeType="image/svg+xml"/></figure>"##
      + ##"<lb facs="#z-L2"/><note rendition="#mark-copy-binding" type="binding" subtype="copy">HAMLET</note>"##
      + ##"<lb facs="#z-L3"/><note rendition="#mark-copy-binding" type="binding" subtype="copy">SHAKESPEARE</note>"##
      + ##"<figure facs="#z-fig-3"><graphic url="/mission-control/calibration-figures/z-fig-3.svg" mimeType="image/svg+xml"/></figure>"##
      + ##"<figure facs="#z-fig-1"><graphic url="/mission-control/calibration-figures/z-fig-1.svg" mimeType="image/svg+xml"/></figure>"##
      + ##"<lb facs="#z-L6"/><note rendition="#mark-copy-binding" type="binding" subtype="copy">LONDON 1603</note></body></text></TEI>"##
    let nodes = elements(in: TEIView(teiXml: document).build())
    let sections = classed("tei-section", in: nodes)
    XCTAssertEqual(sections.count, 1, "all 6 front-cover zone-placed elements must share one .tei-section")
    let sectionNodes = elements(in: sections[0])
    XCTAssertEqual(classed("tei-figure", in: sectionNodes).count, 3)
    XCTAssertEqual(classed("tei-line", in: sectionNodes).map { text(of: $0) }, ["HAMLET", "SHAKESPEARE", "LONDON 1603"])
  }

  /// A framed `<ab>` with logical per-side `double` borders and named `border-color`
  /// keeps `css:border-color=<name>` in `data-rend` (never raw inline CSS), paints
  /// double borders at `3 * --border-width-base` and border color via palette tokens,
  /// leaves inner black text uncolored, and preserves inline colored `<w>`/`<pc>` zone links.
  func testFramedBlockPerSideDoubleBordersAndNamedBorderColor() throws {
    let xml = ##"""
      <TEI xmlns="http://www.tei-c.org/ns/1.0">
        <teiHeader><encodingDesc><tagsDecl>
          <rendition xml:id="frame-red" scheme="css">border-inline-start-style:double;border-inline-end-style:double;border-color:red;padding-inline:0.4em</rendition>
        </tagsDecl></encodingDesc></teiHeader>
        <facsimile>
          <surface n="1" ulx="0" uly="0" lrx="1000" lry="1000">
            <graphic url="https://web-tests.invalid/iiif/1/full/max/0/default.jpg"/>
            <zone xml:id="z1" ulx="200" uly="100" lrx="230" lry="130"/>
            <zone xml:id="z2" ulx="240" uly="100" lrx="270" lry="130"/>
          </surface>
        </facsimile>
        <text><body>
          <pb n="1" facs="https://web-tests.invalid/iiif/1/full/max/0/default.jpg"/>
          <ab rendition="#frame-red"><lb/>Black text <hi rend="color(red)"><w facs="#z1">॥</w></hi> <hi rend="color(red)"><pc facs="#z2">॥</pc></hi></ab>
          <ab style="border-color:red"><lb/>Unboxed</ab>
        </body></text>
      </TEI>
      """##
    let (root, rawCSS) = try capture { TEIView(teiXml: xml, marksWords: true).build() }
    let nodes = elements(in: root)
    let box = try XCTUnwrap(classed("tei-box", in: nodes).first)
    let boxRendTokens = (attribute("data-rend", of: box) ?? "").split(whereSeparator: \.isWhitespace).map(String.init)
    XCTAssertTrue(boxRendTokens.contains("css:border-color=red"), boxRendTokens.joined(separator: " "))
    XCTAssertTrue(boxRendTokens.contains("css:border-inline-start-style=double"), boxRendTokens.joined(separator: " "))
    XCTAssertTrue(boxRendTokens.contains("css:border-inline-end-style=double"), boxRendTokens.joined(separator: " "))
    XCTAssertFalse(boxRendTokens.contains("color(red)"), boxRendTokens.joined(separator: " "))

    let boxStyle = attribute("style", of: box) ?? ""
    XCTAssertEqual(boxStyle, "border-inline-start-style:double;border-inline-end-style:double;padding-inline:0.4em;")
    XCTAssertFalse(boxStyle.contains("border-color"), boxStyle)

    // No element anywhere in the rendered page leaks raw `border-color:` inline.
    XCTAssertFalse(nodes.contains { (attribute("style", of: $0) ?? "").contains("border-color") })

    // Inner black text stays uncolored while red `॥` runs keep `data-rend="color(red)"` and zone links.
    let boxNodes = elements(in: box)
    let line = try XCTUnwrap(classed("tei-line", in: boxNodes).first)
    XCTAssertEqual(attribute("data-rend", of: line), "")
    XCTAssertEqual(attribute("style", of: line), "")
    let runs = classed("tei-run", in: boxNodes)
    let blackRuns = runs.filter { text(of: $0) == "Black" || text(of: $0) == "text" }
    XCTAssertEqual(blackRuns.count, 2)
    XCTAssertTrue(blackRuns.allSatisfy { (attribute("data-rend", of: $0) ?? "").isEmpty })

    let wordSpans = classed("tei-word", in: boxNodes).filter { text(of: $0) == "॥" }
    XCTAssertEqual(wordSpans.count, 2)
    XCTAssertEqual(wordSpans.compactMap { attribute("data-word-id", of: $0) }, ["z1", "z2"])
    for wordSpan in wordSpans {
      let dandaRun = try XCTUnwrap(classed("tei-run", in: elements(in: wordSpan)).first)
      XCTAssertEqual(attribute("data-rend", of: dandaRun), "color(red)")
    }
    let page = try XCTUnwrap(classed("tei-page", in: nodes).first)
    let wordZones = attribute("data-word-zones", of: page) ?? ""
    for (wordSpan, zoneID) in zip(wordSpans, ["z1", "z2"]) {
      let place = "\(try XCTUnwrap(attribute("data-line", of: wordSpan))):\(try XCTUnwrap(attribute("data-word", of: wordSpan)))"
      XCTAssertTrue(wordZones.contains("\(place) \(zoneID)"), wordZones)
    }
    let expectedWordGeometry =
      "z1 0 0 200 100 230 100 230 130 200 130;z2 0 0 240 100 270 100 270 130 240 130"
    XCTAssertEqual(attribute("data-word-geometry", of: page), expectedWordGeometry)

    // Deferred (?part=zones) and comparison (renderingOnly) pages serialize identical word geometry.
    let parsedPage = try XCTUnwrap(TEIRenderer.pages(in: xml, marksWords: true).first)
    let carrier = try XCTUnwrap(TEIView.zonesCarrierView(page: parsedPage) as? DOM.Element)
    XCTAssertEqual(attribute("data-word-geometry", of: carrier), expectedWordGeometry)
    let comparePage = try XCTUnwrap(
      classed("tei-page", in: elements(in: TEIView(teiXml: xml, marksWords: true, renderingOnly: true).build())).first)
    XCTAssertEqual(attribute("data-word-geometry", of: comparePage), expectedWordGeometry)

    // Stylesheet emits 3x `--border-width-base` for every double border side and palette tokens after ink rules.
    let css = compactCSS(rawCSS)
    let rules = css.components(separatedBy: "}")
    let baseBoxRule = try XCTUnwrap(rules.first { $0.contains(".tei-view .tei-box{") })
    XCTAssertTrue(baseBoxRule.contains("border-width:\(borderWidthBase.value)"), baseBoxRule)
    XCTAssertTrue(baseBoxRule.contains("border-color:currentcolor"), baseBoxRule)
    XCTAssertTrue(baseBoxRule.contains("color:\(colorBase.value)"), baseBoxRule)
    XCTAssertFalse(baseBoxRule.contains("border-style"), baseBoxRule)

    for (styleProp, widthProp) in [
      ("border-style", "border-width"),
      ("border-inline-style", "border-inline-width"),
      ("border-block-style", "border-block-width"),
      ("border-inline-start-style", "border-inline-start-width"),
      ("border-inline-end-style", "border-inline-end-width"),
      ("border-block-start-style", "border-block-start-width"),
      ("border-block-end-style", "border-block-end-width"),
    ] {
      let expectedBoxSelector = ".tei-box[data-rend~='css:\(styleProp)=double']"
      let expectedRuleSelector = ".tei-rule[data-rend~='css:\(styleProp)=double']"
      let matched = try XCTUnwrap(rules.first { $0.contains(expectedBoxSelector) }, "Missing \(expectedBoxSelector)")
      XCTAssertTrue(matched.contains(expectedRuleSelector), "Missing \(expectedRuleSelector) in \(matched)")
      XCTAssertTrue(matched.contains("\(widthProp):calc(3 * \(borderWidthBase.value))"), matched)
    }

    let lastInkRuleIndex = try XCTUnwrap(rules.lastIndex { $0.contains(".tei-box[data-rend~='color(black)']") })
    XCTAssertTrue(rules[lastInkRuleIndex].contains(".tei-rule[data-rend~='color(black)']"), rules[lastInkRuleIndex])
    var previousPropertyMaxIndex = lastInkRuleIndex
    for property in TEIView.borderColorProperties {
      var currentPropertyMinIndex = Int.max
      var currentPropertyMaxIndex = -1
      for (name, ink) in TEIView.inks {
        let expectedBoxSelector = ".tei-box[data-rend~='css:\(property)=\(name)']"
        let expectedRuleSelector = ".tei-rule[data-rend~='css:\(property)=\(name)']"
        let idx = try XCTUnwrap(rules.firstIndex { $0.contains(expectedBoxSelector) }, "Missing \(expectedBoxSelector)")
        XCTAssertTrue(rules[idx].contains(expectedRuleSelector), "Missing \(expectedRuleSelector) in \(rules[idx])")
        XCTAssertTrue(rules[idx].contains("\(property):\(ink.value)"), rules[idx])
        currentPropertyMinIndex = min(currentPropertyMinIndex, idx)
        currentPropertyMaxIndex = max(currentPropertyMaxIndex, idx)
      }
      XCTAssertGreaterThan(
        currentPropertyMinIndex, previousPropertyMaxIndex,
        "\(property) palette rules must follow earlier broader border-color rules")
      previousPropertyMaxIndex = currentPropertyMaxIndex
    }
  }

  /// A ruled `<div rendition="#frame-1">` wrapping multiple `<ab>`s—including a
  /// shaded `<ab rendition="#fill-1">`—renders ONE continuous outer `.tei-box`
  /// carrying the frame borders with a nested inner `.tei-box` for the fill.
  func testNestedRuledFrameDivAndShadedAbComposeWithoutSplittingOuterFrame() throws {
    let xml = ##"""
      <TEI xmlns="http://www.tei-c.org/ns/1.0">
        <teiHeader><encodingDesc><tagsDecl>
          <rendition xml:id="frame-1" scheme="css">border-inline-start-style:double;border-inline-end-style:double;border-color:red;padding-inline:0.2rem</rendition>
          <rendition xml:id="fill-1" scheme="css">background-color:#d7e4f3;padding:0.5rem</rendition>
        </tagsDecl></encodingDesc></teiHeader>
        <text><body>
          <pb n="1"/>
          <div rendition="#frame-1">
            <ab><lb/>First outer line</ab>
            <ab rendition="#fill-1"><lb/>Shaded inner line</ab>
            <ab rend="align(center)"><lb/>Centered outer line</ab>
          </div>
        </body></text>
      </TEI>
      """##
    let nodes = elements(in: TEIView(teiXml: xml).build())
    let allBoxes = classed("tei-box", in: nodes)
    let frameBoxes = allBoxes.filter { (attribute("data-rend", of: $0) ?? "").contains("css:border-inline-start-style=double") }
    let fillBoxes = allBoxes.filter { (attribute("data-rend", of: $0) ?? "").contains("css:background-color=#d7e4f3") }
    XCTAssertEqual(frameBoxes.count, 1, "Enclosing ruled frame must stay one continuous .tei-box")
    XCTAssertEqual(fillBoxes.count, 1, "Inner shaded <ab> must render one nested .tei-box")
    let nestedInsideFrame = classed("tei-box", in: elements(in: frameBoxes[0])).filter {
      (attribute("data-rend", of: $0) ?? "").contains("css:background-color=#d7e4f3")
    }
    XCTAssertEqual(nestedInsideFrame.count, 1, "Shaded .tei-box must nest inside the ruled frame .tei-box")
    XCTAssertTrue(text(of: frameBoxes[0]).contains("First outer line"))
    XCTAssertTrue(text(of: frameBoxes[0]).contains("Shaded inner line"))
    XCTAssertTrue(text(of: frameBoxes[0]).contains("Centered outer line"))
    XCTAssertEqual(text(of: fillBoxes[0]).trimmingCharacters(in: .whitespacesAndNewlines), "Shaded inner line")
  }

  func testInterlineSpaceSuppressedBetweenNoSpaceScriptsAndPreservedForLatin() throws {
    let cjk = ##"<TEI><text><body><pb n="1"/><p>天地<lb/>玄黄</p></body></text></TEI>"##
    let cjkRoot = TEIView(teiXml: cjk).build()
    let cjkLayer = try XCTUnwrap(elements(in: cjkRoot).first { attribute("data-layer", of: $0) == "rendering" })
    XCTAssertEqual(text(of: cjkLayer), "天地玄黄")

    let thai = ##"<TEI><text><body><pb n="1"/><p>ภาษา<lb/>ไทย</p></body></text></TEI>"##
    let thaiRoot = TEIView(teiXml: thai).build()
    let thaiLayer = try XCTUnwrap(elements(in: thaiRoot).first { attribute("data-layer", of: $0) == "rendering" })
    XCTAssertEqual(text(of: thaiLayer), "ภาษาไทย")

    let latin = ##"<TEI><text><body><pb n="1"/><p>Hello<lb/>world</p></body></text></TEI>"##
    let latinRoot = TEIView(teiXml: latin).build()
    let latinLayer = try XCTUnwrap(elements(in: latinRoot).first { attribute("data-layer", of: $0) == "rendering" })
    XCTAssertEqual(text(of: latinLayer), "Hello world")
  }

  func testWhiteInkAdaptsToThemeAndFilledBoxStampsContrastSurface() throws {
    let whiteInk = try XCTUnwrap(TEIView.inks.first { $0.name == "white" }?.ink)
    XCTAssertEqual(whiteInk.value, colorBase.value)
    XCTAssertEqual(TEIView.boxSurfaceTone(of: "css:background-color=#d7e4f3"), "light")
    XCTAssertEqual(TEIView.boxSurfaceTone(of: "css:background-color=#112233"), "dark")
    XCTAssertEqual(TEIView.boxSurfaceTone(of: "css:background-color=#fff"), "light")
    XCTAssertEqual(TEIView.boxSurfaceTone(of: "css:background-color=#000"), "dark")
    XCTAssertNil(TEIView.boxSurfaceTone(of: "align(center)"))

    let xml = ##"""
      <TEI xmlns="http://www.tei-c.org/ns/1.0">
        <teiHeader><encodingDesc><tagsDecl>
          <rendition xml:id="light-box" scheme="css">background-color:#d7e4f3;padding:0.5rem</rendition>
          <rendition xml:id="dark-box" scheme="css">background-color:#101820;padding:0.5rem</rendition>
        </tagsDecl></encodingDesc></teiHeader>
        <text><body>
          <pb n="1"/>
          <ab rendition="#light-box">Light surface</ab>
          <ab rendition="#dark-box" rend="color(white)">Dark surface</ab>
        </body></text>
      </TEI>
      """##
    var node: DOM.Node?
    let css = HTMLGlobalStyle.collecting { node = TEIView(teiXml: xml).build() }
      .currentStyleSheets().map(\.css).joined(separator: "\n")
    let boxes = classed("tei-box", in: elements(in: try XCTUnwrap(node)))
    let lightBox = try XCTUnwrap(boxes.first { attribute("data-box-surface", of: $0) == "light" })
    let darkBox = try XCTUnwrap(boxes.first { attribute("data-box-surface", of: $0) == "dark" })
    XCTAssertTrue((attribute("style", of: lightBox) ?? "").contains("background-color:#d7e4f3"))
    XCTAssertTrue((attribute("style", of: darkBox) ?? "").contains("background-color:#101820"))
    XCTAssertTrue(css.contains("--tei-box-ink: var(--color-base-fixed)") || css.contains("--tei-box-ink:var(--color-base-fixed)"), css)
    XCTAssertTrue(css.contains("--tei-box-ink: var(--color-inverted-fixed)") || css.contains("--tei-box-ink:var(--color-inverted-fixed)"), css)
    XCTAssertTrue(css.contains("[data-box-surface='dark'][data-rend~='color(white)']"), css)
  }

  func testVerticalReflowTypeAreaAndColumnGridCSS() throws {
    let tei = ##"""
      <TEI><text xml:lang="lzh"><body><pb n="1"/><p>天地</p></body></text></TEI>
      """##
    let css = HTMLGlobalStyle.collecting { _ = TEIView(teiXml: tei, writingMode: "vertical-rl").build() }
      .currentStyleSheets().map(\.css).joined(separator: "\n")
    XCTAssertTrue(css.contains("container-type: normal") || css.contains("container-type:normal"), css)
    XCTAssertTrue(css.contains("--tei-reflow-height"), css)
    XCTAssertTrue(css.contains("grid-auto-flow: row") || css.contains("grid-auto-flow:row"), css)
  }

  /// Centered facsimile `.tei-line` elements stay block containers (inline
  /// formatting contexts) rather than flex containers, so inter-word space
  /// runs never collapse and mixed-script Bidi runs reorder normally while
  /// lines wider than the measure still center geometrically.
  func testCenteredFacsimileLinesPreserveInlineFormattingContext() throws {
    let tei = #"<TEI><text><body><pb n="1"/><p rend="align(center)"><w>Hello</w> <foreign xml:lang="ara"><w>سلام</w></foreign><lb/></p></body></text></TEI>"#
    let (_, rawCSS) = try capture { TEIView(teiXml: tei).build() }
    let css = compactCSS(rawCSS)
    let rules = css.components(separatedBy: "}")

    let centeredLineRule = try XCTUnwrap(
      rules.first {
        $0.contains(".tei-block[data-rend~='align(center)'] > .tei-line:not(.tei-figure):not(.tei-line-leadered)")
      },
      "Missing centered facsimile .tei-line rule"
    )
    XCTAssertTrue(centeredLineRule.contains("display:block"), centeredLineRule)
    XCTAssertTrue(centeredLineRule.contains("align-self:center"), centeredLineRule)
    XCTAssertTrue(centeredLineRule.contains("inline-size:max-content"), centeredLineRule)
    XCTAssertTrue(centeredLineRule.contains("min-inline-size:100%"), centeredLineRule)
    XCTAssertTrue(centeredLineRule.contains("text-align:center"), centeredLineRule)
    XCTAssertFalse(centeredLineRule.contains("display:flex"), centeredLineRule)
    XCTAssertFalse(centeredLineRule.contains("justify-content:center"), centeredLineRule)

    let centeredBlockRule = try XCTUnwrap(
      rules.first {
        $0.contains(".tei-page-text:not([data-reflow='true'] *) .tei-block[data-rend~='align(center)']")
          && !$0.contains("> .tei-line")
      },
      "Missing centered facsimile .tei-block column flex rule"
    )
    XCTAssertTrue(centeredBlockRule.contains("display:flex"), centeredBlockRule)
    XCTAssertTrue(centeredBlockRule.contains("flex-direction:column"), centeredBlockRule)
  }

  /// Multi-column layout walks lines in document order: spanning headers stay
  /// above `.tei-columns`, catchwords/footers after columns stay below
  /// `.tei-columns`, consecutive multi-column blocks split when column numbers
  /// reset, and single-column runs stay in plain flow.
  func testMultiColumnLayoutPreservesDocumentOrderAndSplitsResetColumnBlocks() throws {
    func contentLines(_ body: String) throws -> [TEILine] {
      let page = try XCTUnwrap(
        TEIRenderer.pages(in: #"<TEI><text><body><pb n="1"/>\#(body)</body></text></TEI>"#).first
      )
      return page.lines.filter {
        if case .mark = $0.kind { return false }
        return true
      }
    }

    let headerLines = try contentLines(#"<p>Running head<lb/></p>"#)
    let firstColumns = try contentLines(#"<div style="column-gap:2em"><cb/><p>Col 1A<lb/></p><cb/><p>Col 2A<lb/></p></div>"#)
    let secondColumns = try contentLines(#"<div style="column-gap:3em"><cb/><p>Col 1B<lb/></p><cb/><p>Col 2B<lb/></p></div>"#)
    let footerLines = try contentLines(#"<fw type="catch">Catchword</fw>"#)

    let pageWithFooter = TEIPage(
      label: "1",
      facsimileURL: "",
      lines: headerLines + firstColumns + footerLines,
      markup: ""
    )
    let footerRoot = TEIView(teiXml: "", parsedPages: [pageWithFooter]).build()
    let footerLayer = try XCTUnwrap(
      elements(in: footerRoot).first { attribute("data-layer", of: $0) == "rendering" }
    )
    let directChildren = footerLayer.children.compactMap { $0 as? DOM.Element }
    XCTAssertEqual(directChildren.count, 3)
    XCTAssertTrue(text(of: directChildren[0]).contains("Running head"))
    XCTAssertEqual(attribute("class", of: directChildren[1]), "tei-columns")
    XCTAssertTrue(text(of: directChildren[1]).contains("Col 1A"))
    XCTAssertTrue(text(of: directChildren[1]).contains("Col 2A"))
    XCTAssertTrue(text(of: directChildren[2]).contains("Catchword"))

    let twoBlocksPage = TEIPage(
      label: "1",
      facsimileURL: "",
      lines: firstColumns + secondColumns,
      markup: ""
    )
    let twoBlocksRoot = TEIView(teiXml: "", parsedPages: [twoBlocksPage]).build()
    let columnGroups = classed("tei-columns", in: elements(in: twoBlocksRoot))
    XCTAssertEqual(columnGroups.count, 2)
    XCTAssertEqual(columnGroups.compactMap { attribute("data-tei-column-group", of: $0) }, ["1", "2"])
    XCTAssertEqual(attribute("style", of: columnGroups[0]), "--tei-column-gap:2em;")
    XCTAssertEqual(attribute("style", of: columnGroups[1]), "--tei-column-gap:3em;")
    XCTAssertTrue(text(of: columnGroups[0]).contains("Col 1A") && text(of: columnGroups[0]).contains("Col 2A"))
    XCTAssertTrue(text(of: columnGroups[1]).contains("Col 1B") && text(of: columnGroups[1]).contains("Col 2B"))

    let singleColumnLines = try contentLines(#"<cb/><p>Only one column<lb/></p>"#)
    let singleColPage = TEIPage(
      label: "1",
      facsimileURL: "",
      lines: headerLines + singleColumnLines + footerLines,
      markup: ""
    )
    let singleColRoot = TEIView(teiXml: "", parsedPages: [singleColPage]).build()
    XCTAssertTrue(classed("tei-columns", in: elements(in: singleColRoot)).isEmpty)
    let singleLayer = try XCTUnwrap(
      elements(in: singleColRoot).first { attribute("data-layer", of: $0) == "rendering" }
    )
    XCTAssertEqual(text(of: singleLayer), "Running headOnly one columnCatchword")
  }

  /// Nested multi-column containers render as nested `.tei-columns` inside
  /// their enclosing `.tei-column` cell and resume the outer column cleanly
  /// after closing, stamping hierarchical `data-tei-column-group` paths on
  /// both `.tei-columns` and each direct `.tei-column`.
  func testNestedColumnsKeepTrailingOuterTextInOuterColumn() throws {
    let body = #"""
      <div style="column-gap:2.5em">
        <cb/><p>Outer 1</p>
        <cb/><p>Outer 2A</p>
        <note place="foot" style="column-gap:1.5em"><cb/>Inner 1<lb/><cb/>Inner 2<lb/></note>
        <p>Outer 2B</p>
      </div>
      <p>Plain</p>
      """#
    let nodes = view(body)
    let rendering = try XCTUnwrap(nodes.first { attribute("data-layer", of: $0) == "rendering" })
    let topChildren = rendering.children.compactMap { $0 as? DOM.Element }
    XCTAssertEqual(topChildren.count, 2)
    XCTAssertEqual(attribute("class", of: topChildren[0]), "tei-columns")
    XCTAssertEqual(attribute("data-tei-column-group", of: topChildren[0]), "1")
    XCTAssertEqual(attribute("style", of: topChildren[0]), "--tei-column-gap:2.5em;")
    XCTAssertEqual(text(of: topChildren[1]).trimmingCharacters(in: .whitespacesAndNewlines), "Plain")

    let outerColumns = topChildren[0].children.compactMap { $0 as? DOM.Element }
    XCTAssertEqual(outerColumns.count, 2)
    XCTAssertEqual(outerColumns.compactMap { attribute("data-tei-column-group", of: $0) }, ["1", "1"])
    XCTAssertEqual(outerColumns.compactMap { attribute("data-tei-column", of: $0) }, ["1", "2"])
    XCTAssertEqual(text(of: outerColumns[0]).trimmingCharacters(in: .whitespacesAndNewlines), "Outer 1")

    // Outer column 2 holds `Outer 2A`, then the nested `.tei-columns`, then `Outer 2B`.
    let outerCol2Children = outerColumns[1].children.compactMap { $0 as? DOM.Element }
    XCTAssertEqual(outerCol2Children.count, 3)
    XCTAssertEqual(text(of: outerCol2Children[0]).trimmingCharacters(in: .whitespacesAndNewlines), "Outer 2A")
    XCTAssertEqual(attribute("class", of: outerCol2Children[1]), "tei-columns")
    XCTAssertEqual(attribute("data-tei-column-group", of: outerCol2Children[1]), "1.2.1")
    XCTAssertEqual(attribute("style", of: outerCol2Children[1]), "--tei-column-gap:1.5em;")
    XCTAssertEqual(text(of: outerCol2Children[2]).trimmingCharacters(in: .whitespacesAndNewlines), "Outer 2B")

    let innerColumns = outerCol2Children[1].children.compactMap { $0 as? DOM.Element }
    XCTAssertEqual(innerColumns.count, 2)
    XCTAssertEqual(innerColumns.compactMap { attribute("data-tei-column-group", of: $0) }, ["1.2.1", "1.2.1"])
    XCTAssertEqual(innerColumns.compactMap { attribute("data-tei-column", of: $0) }, ["1", "2"])
    XCTAssertEqual(text(of: innerColumns[0]).trimmingCharacters(in: .whitespacesAndNewlines), "Inner 1")
    XCTAssertEqual(text(of: innerColumns[1]).trimmingCharacters(in: .whitespacesAndNewlines), "Inner 2")
    XCTAssertFalse(text(of: outerCol2Children[1]).contains("Outer 2B"))
  }

  /// A double-ruled multi-column pothi frame reconstructs ONE outer `.tei-box`
  /// around the frame's header, `.tei-columns`, and footer with zero false
  /// gutter borders inside `.tei-column` cells, while column-local boxes and
  /// adjacent identically-styled boxes stay distinct `.tei-box` elements.
  func testBorderedMultiColumnFrameWrapsColumnsWithoutGutterBorders() throws {
    let pothiXML = ##"""
      <TEI xmlns="http://www.tei-c.org/ns/1.0">
        <teiHeader><encodingDesc><tagsDecl>
          <rendition xml:id="pothi-frame" scheme="css">border-inline-start-style:double;border-inline-end-style:double;border-color:red;padding-inline:0.4em</rendition>
          <rendition xml:id="fill-1" scheme="css">background-color:#d7e4f3;padding:0.5em</rendition>
        </tagsDecl></encodingDesc></teiHeader>
        <text><body>
          <pb n="1"/>
          <div rendition="#pothi-frame">
            <head>Sutra Header</head>
            <div style="column-gap:2em">
              <cb/><p>Col 1 plain</p>
              <ab rendition="#fill-1"><lb/>Col 1 shaded</ab>
              <cb/><p>Col 2 plain</p>
            </div>
            <fw type="catch">Frame Footer</fw>
          </div>
        </body></text>
      </TEI>
      """##
    let nodes = elements(in: TEIView(teiXml: pothiXML).build())
    let allBoxes = classed("tei-box", in: nodes)
    let frameBoxes = allBoxes.filter {
      (attribute("data-rend", of: $0) ?? "").contains("css:border-inline-start-style=double")
    }
    XCTAssertEqual(frameBoxes.count, 1, "Enclosing pothi frame must emit one outer .tei-box with zero gutter borders")
    let frameChildren = frameBoxes[0].children.compactMap { $0 as? DOM.Element }
    XCTAssertEqual(frameChildren.count, 3)
    XCTAssertTrue(text(of: frameChildren[0]).contains("Sutra Header"))
    XCTAssertEqual(attribute("class", of: frameChildren[1]), "tei-columns")
    XCTAssertEqual(attribute("data-tei-column-group", of: frameChildren[1]), "1")
    XCTAssertTrue(text(of: frameChildren[2]).contains("Frame Footer"))

    let columns = classed("tei-column", in: elements(in: frameChildren[1]))
    XCTAssertEqual(columns.count, 2)
    for col in columns {
      let gutterFrames = classed("tei-box", in: elements(in: col)).filter {
        (attribute("data-rend", of: $0) ?? "").contains("css:border-inline-start-style=double")
      }
      XCTAssertTrue(gutterFrames.isEmpty, "Columns must not repeat the enclosing pothi frame border")
    }
    let col1Shaded = classed("tei-box", in: elements(in: columns[0])).filter {
      (attribute("data-rend", of: $0) ?? "").contains("css:background-color=#d7e4f3")
    }
    XCTAssertEqual(col1Shaded.count, 1, "Column-local shaded box must remain inside column 1")
    XCTAssertTrue(classed("tei-box", in: elements(in: columns[1])).isEmpty)

    // Single element declaring both pothi frame border and column-gap also yields one outer box.
    let combinedXML = ##"""
      <TEI xmlns="http://www.tei-c.org/ns/1.0">
        <teiHeader><encodingDesc><tagsDecl>
          <rendition xml:id="pothi-frame" scheme="css">border-inline-start-style:double;border-inline-end-style:double;border-color:red;padding-inline:0.4em</rendition>
        </tagsDecl></encodingDesc></teiHeader>
        <text><body>
          <pb n="1"/>
          <div rendition="#pothi-frame" style="column-gap:2em">
            <cb/><p>Left</p>
            <cb/><p>Right</p>
          </div>
        </body></text>
      </TEI>
      """##
    let combinedNodes = elements(in: TEIView(teiXml: combinedXML).build())
    let combinedBoxes = classed("tei-box", in: combinedNodes)
    XCTAssertEqual(combinedBoxes.count, 1)
    let combinedColumns = classed("tei-columns", in: elements(in: combinedBoxes[0]))
    XCTAssertEqual(combinedColumns.count, 1)
    XCTAssertEqual(attribute("data-tei-column-group", of: combinedColumns[0]), "1")
    XCTAssertEqual(attribute("style", of: combinedColumns[0]), "--tei-column-gap:2em;")

    // Column-local identically-styled boxes stay inside their respective `.tei-column` cells.
    let localBoxNodes = view(#"""
      <div style="column-gap:2em">
        <cb/><ab style="border-style:solid"><lb/>Box 1</ab>
        <cb/><ab style="border-style:solid"><lb/>Box 2</ab>
      </div>
      """#)
    let localRendering = try XCTUnwrap(localBoxNodes.first { attribute("data-layer", of: $0) == "rendering" })
    let localTop = localRendering.children.compactMap { $0 as? DOM.Element }
    XCTAssertEqual(localTop.count, 1)
    XCTAssertEqual(attribute("class", of: localTop[0]), "tei-columns")
    let localCols = classed("tei-column", in: elements(in: localTop[0]))
    XCTAssertEqual(localCols.count, 2)
    XCTAssertEqual(classed("tei-box", in: elements(in: localCols[0])).count, 1)
    XCTAssertEqual(classed("tei-box", in: elements(in: localCols[1])).count, 1)

    // Adjacent identically-styled boxes in plain flow never merge into one `.tei-box`.
    let adjacentNodes = view(#"""
      <ab style="border-style:solid;padding:1em"><lb/>Box A</ab>
      <ab style="border-style:solid;padding:1em"><lb/>Box B</ab>
      """#)
    let adjacentBoxes = classed("tei-box", in: adjacentNodes)
    XCTAssertEqual(adjacentBoxes.count, 2)
    XCTAssertEqual(adjacentBoxes.map { text(of: $0).trimmingCharacters(in: .whitespacesAndNewlines) }, ["Box A", "Box B"])
  }

  /// Sibling boxed multi-column sections and consecutive multi-column sections
  /// on a single page receive distinct `data-tei-column-group` values mirrored
  /// onto every direct `.tei-column`.
  func testSiblingBoxedAndConsecutiveColumnGroupsNeverCollide() throws {
    let nodes = view(#"""
      <div style="border-style:solid;column-gap:2em"><cb/><p>A1</p><cb/><p>A2</p></div>
      <div style="border-style:solid;column-gap:2.5em"><cb/><p>B1</p><cb/><p>B2</p></div>
      <div style="column-gap:3em"><cb/><p>C1</p><cb/><p>C2</p></div>
      """#)
    let groups = classed("tei-columns", in: nodes)
    XCTAssertEqual(groups.compactMap { attribute("data-tei-column-group", of: $0) }, ["1", "2", "3"])
    let cols = classed("tei-column", in: nodes)
    XCTAssertEqual(
      cols.map { "\(attribute("data-tei-column-group", of: $0) ?? ""):\(attribute("data-tei-column", of: $0) ?? "")" },
      ["1:1", "1:2", "2:1", "2:2", "3:1", "3:2"]
    )
  }

  /// `TEIView.outdent(of:)` reads both `rem` (body em, unscaled by element
  /// `font-size`) and `em` (scaled by element `font-size`), respects cascaded
  /// overrides and boxed containers, and emits `--tei-reflow-outdent` while
  /// non-reflow facsimile CSS keeps start-edge padding at least that outdent.
  func testOutdentParsesRemEmAndBoxedNegativeMarginsAndProtectsFacsimileStartPadding() throws {
    let remLine = TEILine(kind: .text, text: "Gerade", rend: "css:font-size=1.5rem css:margin-inline-start=-2.1rem")
    XCTAssertEqual(TEIView.outdent(of: [remLine]), 2.1, accuracy: 1e-9)

    let emLine = TEILine(kind: .text, text: "Tragicall", rend: "css:font-size=2em css:margin-inline-start=-1.25em")
    XCTAssertEqual(TEIView.outdent(of: [emLine]), 2.5, accuracy: 1e-9)

    let overriddenLine = TEILine(
      kind: .text, text: "Reset", rend: "css:margin-inline-start=-3rem css:margin-inline-start=0.5rem")
    XCTAssertEqual(TEIView.outdent(of: [overriddenLine]), 0, accuracy: 1e-9)

    let positiveLine = TEILine(kind: .text, text: "Indented", rend: "css:margin-inline-start=2rem")
    XCTAssertEqual(TEIView.outdent(of: [positiveLine]), 0, accuracy: 1e-9)

    let document = """
      <TEI xmlns="http://www.tei-c.org/ns/1.0"><teiHeader><encodingDesc><tagsDecl>\
      <rendition xml:id="text-block" scheme="css" selector="text">font-size:20px;inline-size:30em;block-size:40em;margin:2em 2em 2em 1em</rendition>\
      <rendition xml:id="dp-1" scheme="css">margin-inline-start:-2.1rem</rendition>\
      </tagsDecl></encodingDesc></teiHeader>\
      <text><body>\
      <pb n="1" facs="https://web-tests.invalid/iiif/1"/>\
      <ab rendition="#dp-1"><lb/>Gerade davon wollt' ich sprechen</ab>\
      <ab style="border-style:solid;margin-inline-start:-2.4rem"><lb/>Boxed outdent</ab>\
      </body></text></TEI>
      """
    let (root, rawCSS) = try capture { TEIView(teiXml: document).build() }
    let nodes = elements(in: root)
    let layer = try XCTUnwrap(nodes.first { attribute("data-layer", of: $0) == "rendering" })
    let layerStyle = attribute("style", of: layer) ?? ""
    XCTAssertTrue(layerStyle.contains("--tei-reflow-outdent: 2.4rem"), layerStyle)

    let css = compactCSS(rawCSS)
    let rules = css.components(separatedBy: "}")
    XCTAssertTrue(
      css.contains("max(calc(var(--tei-type-area-left) * 1em), var(--tei-reflow-outdent, 0rem))"),
      "Non-reflow LTR type-area padding must reserve at least `--tei-reflow-outdent`: \(css)"
    )
    XCTAssertTrue(
      css.contains("padding-right:max(calc(var(--tei-type-area-right) * 1em), var(--tei-reflow-outdent, 0rem))"),
      "Non-reflow RTL type-area padding must reserve at least `--tei-reflow-outdent` on physical right"
    )
    XCTAssertTrue(
      css.contains("padding-top:max(calc(var(--tei-type-area-head) * 1em), var(--tei-reflow-outdent, 0rem))"),
      "Non-reflow vertical type-area padding must reserve at least `--tei-reflow-outdent` on physical top"
    )
    let plainNonReflowRule = try XCTUnwrap(
      rules.first { $0.contains(".tei-page-text:not([data-type-area='true']):not([data-reflow='true'] *){") }
    )
    XCTAssertTrue(
      plainNonReflowRule.contains("padding-inline-start:var(--tei-reflow-outdent, 0rem)"),
      "Non-reflow non-type-area page must reserve inline-start padding for `--tei-reflow-outdent`: \(plainNonReflowRule)"
    )
  }
}
