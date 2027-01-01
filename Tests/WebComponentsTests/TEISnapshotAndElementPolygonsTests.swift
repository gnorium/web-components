import DOMBuilder
import WebTypes
import XCTest
import XMLUtilities

@testable import WebComponents

/// Unit tests covering `data-page-snapshot` emission on `.tei-page` and
/// `.tei-page-zones`, precision multi-polygon `data-element-zones` serialization,
/// `data-scan-layout` polygon/block/baseline fidelity, and persistent `data-word-id` emission.
final class TEISnapshotAndElementPolygonsTests: XCTestCase {
  private static let service = "https://web-tests.invalid/iiif/wave42"

  private func elements(in node: DOM.Node) -> [DOM.Element] {
    guard let element = node as? DOM.Element else { return [] }
    return [element] + element.children.flatMap { elements(in: $0) }
  }

  private func attribute(_ name: String, of element: DOM.Element) -> String? {
    element.attributes.first { $0.0 == name }?.1
  }

  private func classed(_ name: String, in nodes: [DOM.Element]) -> [DOM.Element] {
    nodes.filter { (attribute("class", of: $0) ?? "").split(separator: " ").contains { $0 == name } }
  }

  private func parseElementZones(_ raw: String) -> [(element: Int, polygons: [String])] {
    guard !raw.isEmpty else { return [] }
    return raw.split(separator: ";").compactMap { entry in
      guard let colon = entry.firstIndex(of: ":"),
        let index = Int(entry[..<colon])
      else { return nil }
      let polygons = entry[entry.index(after: colon)...].split(separator: "|").map(String.init)
      return (element: index, polygons: polygons)
    }
  }

  private func baseDocument(
    renditionCSS: String = "font-size:1.1rem",
    lineZone: String = #"<zone xml:id="z-L1" ulx="100" uly="100" lrx="400" lry="130"/>"#,
    body: String = ##"<ab><lb facs="#z-L1"/><w xml:id="w1" facs="#p1-wz1">First</w><lb/><w xml:id="w2">Second</w></ab>"##
  ) -> String {
    #"""
      <TEI xmlns="http://www.tei-c.org/ns/1.0">
        <teiHeader><encodingDesc><tagsDecl>
          <rendition xml:id="r1" scheme="css">\#(renditionCSS)</rendition>
        </tagsDecl></encodingDesc></teiHeader>
        <facsimile><surface n="1" ulx="0" uly="0" lrx="1000" lry="1000">
          <graphic url="\#(Self.service)/full/max/0/default.jpg" width="1000px" height="1200px"/>
          <zone xml:id="p1-textblock" type="textblock" points="100,100 900,100 900,900 100,900"/>
          <zone type="block" subtype="main" points="100,100 900,100 900,900 100,900"/>
          <zone type="line" points="100,100 400,100 400,130 100,130"><path type="baseline" points="100,126 400,126"/></zone>
          <zone xml:id="p1-wz1" type="word" points="100,100 200,100 200,130 100,130"/>
          \#(lineZone)
        </surface></facsimile>
        <text><body><pb n="1" facs="\#(Self.service)/full/max/0/default.jpg"/>\#(body)</body></text>
      </TEI>
      """#
  }

  // MARK: - Group 1: `data-page-snapshot` on `.tei-page` & `.tei-page-zones`

  func testPageAndZonesCarrierEmitIdenticalPageSnapshotTokenAcrossModes() throws {
    let doc = baseDocument()
    let parsedPage = try XCTUnwrap(TEIRenderer.pages(in: doc, marksWords: true).first)
    let expected = TEIPageSnapshot.token(of: parsedPage)

    XCTAssertTrue(expected.hasPrefix("v1:"), "Snapshot token must carry v1: prefix, got \(expected)")
    let hexPart = String(expected.dropFirst(3))
    XCTAssertEqual(hexPart.count, 32, "Snapshot token must carry 32 lowercase hex chars")
    XCTAssertTrue(hexPart.allSatisfy { ("0"..."9").contains($0) || ("a"..."f").contains($0) }, hexPart)

    // Full page render (eager zones)
    let fullPage = try XCTUnwrap(
      classed("tei-page", in: elements(in: TEIView(teiXml: doc, glossURL: "/gloss").build())).first)
    XCTAssertEqual(attribute("data-page-snapshot", of: fullPage), expected)

    // Deferred zones render (`lazyZones: true`) still stamps `data-page-snapshot`
    let lazyPage = try XCTUnwrap(
      classed("tei-page", in: elements(in: TEIView(teiXml: doc, glossURL: "/gloss", lazyZones: true).build())).first)
    XCTAssertEqual(attribute("data-zones-lazy", of: lazyPage), "true")
    XCTAssertEqual(attribute("data-page-snapshot", of: lazyPage), expected)
    XCTAssertNil(attribute("data-word-geometry", of: lazyPage))
    XCTAssertNil(attribute("data-element-zones", of: lazyPage))

    // `renderingOnly: true` comparison pane stamps `data-page-snapshot` and `data-word-geometry`
    let comparePage = try XCTUnwrap(
      classed("tei-page", in: elements(in: TEIView(teiXml: doc, renderingOnly: true).build())).first)
    XCTAssertEqual(attribute("data-page-snapshot", of: comparePage), expected)
    XCTAssertEqual(attribute("data-word-geometry", of: comparePage), attribute("data-word-geometry", of: fullPage))

    // `editable: true` page stamps `data-page-snapshot`
    let editablePage = try XCTUnwrap(
      classed("tei-page", in: elements(in: TEIView(teiXml: doc, editable: true).build())).first)
    XCTAssertEqual(attribute("data-page-snapshot", of: editablePage), expected)

    // `?part=zones` carrier `.tei-page-zones` stamps the exact same `data-page-snapshot` and `data-word-geometry`
    let carrier = try XCTUnwrap(TEIView.zonesCarrierView(page: parsedPage) as? DOM.Element)
    XCTAssertEqual(attribute("class", of: carrier), "tei-page-zones")
    XCTAssertEqual(attribute("data-page-snapshot", of: carrier), expected)
    XCTAssertNotNil(attribute("data-scan-layout", of: carrier))
    XCTAssertNotNil(attribute("data-word-zones", of: carrier))
    XCTAssertEqual(attribute("data-word-geometry", of: carrier), attribute("data-word-geometry", of: fullPage))
    XCTAssertNotNil(attribute("data-element-zones", of: carrier))
  }

  func testPageSnapshotTokenChangesWhenMarkupSurfaceOrRenditionsChange() throws {
    let baseDoc = baseDocument()
    let baseParsed = try XCTUnwrap(TEIRenderer.pages(in: baseDoc, marksWords: true).first)
    let basePage = try XCTUnwrap(classed("tei-page", in: elements(in: TEIView(teiXml: baseDoc).build())).first)
    let baseRepeat = try XCTUnwrap(classed("tei-page", in: elements(in: TEIView(teiXml: baseDoc).build())).first)
    let baseToken = try XCTUnwrap(attribute("data-page-snapshot", of: basePage))
    XCTAssertEqual(baseToken, attribute("data-page-snapshot", of: baseRepeat), "Snapshot token must be deterministic")

    // Removing line 1 shifts subsequent line numbers and must change snapshot token.
    let shiftedDoc = baseDocument(body: #"<ab><lb/><w xml:id="w2">Second</w></ab>"#)
    let shiftedPage = try XCTUnwrap(classed("tei-page", in: elements(in: TEIView(teiXml: shiftedDoc).build())).first)
    let shiftedParsed = try XCTUnwrap(TEIRenderer.pages(in: shiftedDoc, marksWords: true).first)
    let shiftedCarrier = try XCTUnwrap(TEIView.zonesCarrierView(page: shiftedParsed) as? DOM.Element)
    let shiftedToken = try XCTUnwrap(attribute("data-page-snapshot", of: shiftedPage))
    XCTAssertNotEqual(shiftedToken, baseToken)
    XCTAssertEqual(attribute("data-page-snapshot", of: shiftedCarrier), shiftedToken)

    // Moving a surface zone polygon must change snapshot token so stale `?part=zones` is rejected.
    let movedZoneDoc = baseDocument(lineZone: #"<zone xml:id="z-L1" ulx="100" uly="140" lrx="400" lry="170"/>"#)
    let movedZonePage = try XCTUnwrap(classed("tei-page", in: elements(in: TEIView(teiXml: movedZoneDoc).build())).first)
    let movedZoneParsed = try XCTUnwrap(TEIRenderer.pages(in: movedZoneDoc, marksWords: true).first)
    let movedZoneCarrier = try XCTUnwrap(TEIView.zonesCarrierView(page: movedZoneParsed) as? DOM.Element)
    let movedZoneToken = try XCTUnwrap(attribute("data-page-snapshot", of: movedZonePage))
    XCTAssertNotEqual(movedZoneToken, baseToken)
    XCTAssertEqual(attribute("data-page-snapshot", of: movedZoneCarrier), movedZoneToken)

    // Changing a rendition declaration must change snapshot token.
    let changedRendDoc = baseDocument(renditionCSS: "font-size:1.35rem")
    let changedRendPage = try XCTUnwrap(
      classed("tei-page", in: elements(in: TEIView(teiXml: changedRendDoc).build())).first)
    XCTAssertNotEqual(attribute("data-page-snapshot", of: changedRendPage), baseToken)
    XCTAssertEqual(attribute("data-page-snapshot", of: try XCTUnwrap(TEIView.zonesCarrierView(page: baseParsed) as? DOM.Element)), baseToken)
  }

  // MARK: - Group 2: Precision Multi-Polygon `data-element-zones`

  func testElementZonesDataSerializesMultiPolygonEntriesWithTwoDecimalPrecision() {
    let zones = [
      TEIElementZone(
        element: 1,
        polygons: [
          [0.1, 0.1, 0.2, 0.1, 0.2, 0.12, 0.1, 0.12],
          [0.141214, 0.185126, 0.20043, 0.18524, 0.20035, 0.20719, 0.14113, 0.20707],
        ]),
      TEIElementZone(
        element: 4,
        polygons: [
          [0.5, 0.25, 0.6, 0.25, 0.55, 0.35],
        ]),
    ]
    XCTAssertEqual(
      TEIView.elementZonesData(zones: zones),
      "1:100,100 200,100 200,120 100,120|141.21,185.13 200.43,185.24 200.35,207.19 141.13,207.07;4:500,250 600,250 550,350"
    )
  }

  func testElementZonesDataDropsEmptyDegenerateAndNonFinitePolygonsCleanly() {
    XCTAssertEqual(TEIView.elementZonesData(zones: []), "")

    let malformed = [
      TEIElementZone(element: 0, polygons: []),
      TEIElementZone(
        element: 1,
        polygons: [
          [0.1, 0.1, 0.2, 0.2], // fewer than 3 vertices (< 6 coords)
          [0.1, 0.1, 0.2, 0.1, 0.2, 0.2, 0.1], // odd coordinate count
          [.nan, 0.1, 0.2, 0.1, 0.2, 0.2], // NaN
          [.infinity, 0.1, 0.2, 0.1, 0.2, 0.2], // infinity
        ]),
      TEIElementZone(
        element: 3,
        polygons: [
          [0.1, 0.2], // dropped
          [0.1, 0.1, 0.2, 0.1, 0.2, 0.2], // retained
        ]),
    ]
    XCTAssertEqual(TEIView.elementZonesData(zones: malformed), "3:100,100 200,100 200,200")
  }

  func testDisjointProvenanceNoteAndGlossableFigureEmitIndependentPolygons() throws {
    let imageURL = "\(Self.service)/full/max/0/default.jpg"
    let doc = """
      <TEI xmlns="http://www.tei-c.org/ns/1.0">
        <facsimile><surface n="1" ulx="0" uly="0" lrx="1000" lry="1000">
          <graphic url="\(imageURL)" width="1000px" height="1000px"/>
          <zone xml:id="z-prov-1" ulx="100.25" uly="100.5" lrx="200.75" lry="120.5"/>
          <zone xml:id="z-prov-2" ulx="100.25" uly="180.25" lrx="200.75" lry="200.75"/>
          <zone xml:id="z-fig-1" type="figure" ulx="515.5" uly="348.25" lrx="548.75" lry="395.5"/>
        </surface></facsimile>
        <text><body>
          <pb n="1" facs="\(imageURL)"/>
          <note type="provenance" facs="#z-prov-1 #z-prov-2">Ex libris</note>
          <figure facs="#z-fig-1"><graphic url="/calibration-figures/z-fig-1.svg?image=x" mimeType="image/svg+xml"/></figure>
        </body></text>
      </TEI>
      """

    let builtNodes = elements(in: TEIView(teiXml: doc, glossURL: "/gloss").build())
    let page = try XCTUnwrap(classed("tei-page", in: builtNodes).first)
    let pageAttr = try XCTUnwrap(attribute("data-element-zones", of: page))

    let parsedPage = try XCTUnwrap(TEIRenderer.pages(in: doc, marksWords: true).first)
    let carrier = try XCTUnwrap(TEIView.zonesCarrierView(page: parsedPage) as? DOM.Element)
    XCTAssertEqual(attribute("data-element-zones", of: carrier), pageAttr)

    let entries = parseElementZones(pageAttr)
    // Provenance note (index 0) must keep its 2 disjoint polygons separate — never unioned across the y=120.5..180.25 gap.
    let provenance = try XCTUnwrap(entries.first { $0.element == 0 }, "Expected provenance entry at element 0 in \(pageAttr)")
    XCTAssertEqual(
      provenance.polygons,
      [
        "100.25,100.5 200.75,100.5 200.75,120.5 100.25,120.5",
        "100.25,180.25 200.75,180.25 200.75,200.75 100.25,200.75",
      ])

    // Glossable figure must appear in `data-element-zones` under the exact `data-gloss-element` index rendered on `<figure>`.
    let figureEl = try XCTUnwrap(classed("tei-figure", in: builtNodes).first)
    let figureGlossIndex = try XCTUnwrap(attribute("data-gloss-element", of: figureEl).flatMap(Int.init))
    let figureEntry = try XCTUnwrap(
      entries.first { $0.element == figureGlossIndex },
      "Expected glossable figure element \(figureGlossIndex) in data-element-zones: \(pageAttr)")
    XCTAssertEqual(figureEntry.polygons, ["515.5,348.25 548.75,348.25 548.75,395.5 515.5,395.5"])
  }

  func testRenderingOnlyWithLazyZonesStillEmitsSnapshotAndElementZones() throws {
    let imageURL = "\(Self.service)/full/max/0/default.jpg"
    let doc = """
      <TEI xmlns="http://www.tei-c.org/ns/1.0">
        <facsimile><surface n="1" ulx="0" uly="0" lrx="1000" lry="1000">
          <graphic url="\(imageURL)" width="1000px" height="1000px"/>
          <zone xml:id="z-prov" ulx="120.5" uly="80.25" lrx="320.75" lry="110.5"/>
          <zone xml:id="p1-textblock" type="textblock" points="100,100 900,100 900,900 100,900"/>
          <zone type="block" subtype="main" points="100,100 900,100 900,900 100,900"/>
          <zone type="line" points="100,200 400,200 400,230 100,230"/>
          <zone xml:id="p1-wz1" type="word" points="100,200 180,200 180,230 100,230"/>
        </surface></facsimile>
        <text><body>
          <pb n="1" facs="\(imageURL)"/>
          <note type="provenance" facs="#z-prov">Owner mark</note>
          <ab><lb/><w xml:id="w1" facs="#p1-wz1">Word</w></ab>
        </body></text>
      </TEI>
      """
    let parsedPage = try XCTUnwrap(TEIRenderer.pages(in: doc).first)
    let page = try XCTUnwrap(
      classed("tei-page", in: elements(in: TEIView(teiXml: doc, lazyZones: true, renderingOnly: true).build())).first)

    XCTAssertEqual(attribute("data-page-snapshot", of: page), TEIPageSnapshot.token(of: parsedPage))
    XCTAssertEqual(attribute("data-element-zones", of: page), "0:120.5,80.25 320.75,80.25 320.75,110.5 120.5,110.5")
    XCTAssertEqual(attribute("data-word-zones", of: page), "2:1 p1-wz1")
    XCTAssertEqual(attribute("data-word-geometry", of: page), "p1-wz1 0 0 100 200 180 200 180 230 100 230")
    XCTAssertFalse((attribute("data-scan-layout", of: page) ?? "").isEmpty)
  }

  // MARK: - Group 3: `data-scan-layout` Polygon, Block & Baseline Fidelity

  func testScanLayoutPreservesMultiColumnBlocksSkewedWordPolygonsAndLineBaselines() throws {
    let imageURL = "\(Self.service)/full/max/0/default.jpg"
    let doc = """
      <TEI xmlns="http://www.tei-c.org/ns/1.0">
        <facsimile><surface n="1" ulx="0" uly="0" lrx="1000" lry="1000">
          <graphic url="\(imageURL)" width="2000px" height="2600px"/>
          <zone xml:id="p1-textblock" type="textblock" points="80,100 920,100 920,900 80,900"/>
          <zone type="block" subtype="main" points="80,100 460,100 460,900 80,900"/>
          <zone type="line" points="90.12,200.34 450.56,204.78 450.1,226.9 89.66,222.46">
            <path type="baseline" points="90.12,221.5 450.56,225.94"/>
          </zone>
          <zone xml:id="p1-wz1" type="word" points="370.25,202.1 405.75,204.5 404.9,224.8 369.4,222.4"/>
          <zone type="block" subtype="main" points="540,100 920,100 920,900 540,900"/>
          <zone type="line" points="550,200 910,200 910,225 550,225">
            <path type="baseline" points="550,220 910,220"/>
          </zone>
          <zone xml:id="p1-wz2" type="word" points="550,200 620,200 620,225 550,225"/>
          <zone type="block" subtype="marginalia" points="10,200 70,200 70,260 10,260"/>
          <zone type="line" points="12,205 68,205 68,225 12,225"/>
        </surface></facsimile>
        <text><body><pb n="1" facs="\(imageURL)"/><ab><lb/><w facs="#p1-wz1">food</w><lb/><w facs="#p1-wz2">king</w></ab></body></text>
      </TEI>
      """

    let page = try XCTUnwrap(classed("tei-page", in: elements(in: TEIView(teiXml: doc).build())).first)
    let raw = try XCTUnwrap(attribute("data-scan-layout", of: page))
    let parsedPage = try XCTUnwrap(TEIRenderer.pages(in: doc).first)
    let carrier = try XCTUnwrap(TEIView.zonesCarrierView(page: parsedPage) as? DOM.Element)
    XCTAssertEqual(attribute("data-scan-layout", of: carrier), raw)

    let zones = raw.split(separator: ";").map { $0.split(separator: " ").map(String.init) }
    XCTAssertEqual(zones.map { "\($0[0]) \($0[1])" }, [
      "block main", "line -", "word -",
      "block main", "line -", "word -",
      "block marginalia", "line -",
    ])
    XCTAssertEqual(zones.map(\.count), [11, 15, 11, 11, 15, 11, 11, 11])
    // Skewed 4-corner word polygon preserved verbatim at 2-decimal precision with xml:id
    XCTAssertEqual(
      zones[2],
      ["word", "-", "p1-wz1", "370.25", "202.1", "405.75", "204.5", "404.9", "224.8", "369.4", "222.4"])
    // Line baseline endpoints preserved verbatim after the 4 line corners
    XCTAssertEqual(Array(zones[1][11...]), ["90.12", "221.5", "450.56", "225.94"])
  }

  // MARK: - Group 4: Persistent `data-word-id` Emission on `.tei-word`

  func testWordsEmitPersistentDataWordIDWithXMLIDPreferredOverZoneFallback() throws {
    let imageURL = "\(Self.service)/full/max/0/default.jpg"
    let doc = """
      <TEI xmlns="http://www.tei-c.org/ns/1.0">
        <facsimile><surface n="1" ulx="0" uly="0" lrx="1000" lry="1000">
          <graphic url="\(imageURL)" width="1000px" height="1000px"/>
          <zone xml:id="p1-wz1" ulx="100" uly="100" lrx="200" lry="130"/>
          <zone xml:id="p1-wz3" ulx="320" uly="100" lrx="430" lry="130"/>
        </surface></facsimile>
        <text><body>
          <pb n="1" facs="\(imageURL)"/>
          <p><w xml:id="w1" facs="#p1-wz1">Hamlet</w> <w xml:id="w2">Prince</w> <w facs="#p1-wz3">Denmark</w> King</p>
        </body></text>
      </TEI>
      """

    // With `glossURL != nil`, every `.tei-word` is interactive and carries `data-word-id` (`xml:id` preferred over zone).
    let glossNodes = elements(in: TEIView(teiXml: doc, glossURL: "/gloss").build())
    let glossWords = classed("tei-word", in: glossNodes)
    XCTAssertEqual(glossWords.count, 4)
    XCTAssertEqual(glossWords.map { attribute("data-word-id", of: $0) }, ["w1", "w2", "p1-wz3", nil])
    XCTAssertTrue(glossWords.allSatisfy { attribute("role", of: $0) == "button" })

    let glossPage = try XCTUnwrap(classed("tei-page", in: glossNodes).first)
    XCTAssertEqual(attribute("data-word-zones", of: glossPage), "1:1 p1-wz1;1:3 p1-wz3")
    XCTAssertEqual(
      attribute("data-word-geometry", of: glossPage),
      "p1-wz1 0 0 100 100 200 100 200 130 100 130;p1-wz3 0 0 320 100 430 100 430 130 320 130")

    // With `marksWords: true` and `glossURL: nil`, `data-word-id` is still emitted without interactive `role="button"`.
    let markedNodes = elements(in: TEIView(teiXml: doc, marksWords: true).build())
    let markedWords = classed("tei-word", in: markedNodes)
    XCTAssertEqual(markedWords.count, 4)
    XCTAssertEqual(markedWords.map { attribute("data-word-id", of: $0) }, ["w1", "w2", "p1-wz3", nil])
    XCTAssertTrue(markedWords.allSatisfy { attribute("role", of: $0) == nil })
  }
}
