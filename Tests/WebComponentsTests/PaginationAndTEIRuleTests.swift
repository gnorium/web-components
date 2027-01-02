import CSSBuilder
import DOMBuilder
import DesignTokens
import HTMLBuilder
import WebTypes
import XCTest
import XMLUtilities
@testable import WebComponents

/// Unit tests covering `PaginationURL`, `PaginationView`, and TEI logical
/// geometry/RTL rules (`.tei-box`, `.tei-document-boundary`, `.tei-space`).
final class PaginationAndTEIRuleTests: XCTestCase {
  private func elements(in node: DOM.Node) -> [DOM.Element] {
    guard let element = node as? DOM.Element else { return [] }
    return [element] + element.children.flatMap { elements(in: $0) }
  }

  private func attribute(_ name: String, of element: DOM.Element) -> String? {
    element.attributes.first { $0.0 == name }?.1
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

  // MARK: - PaginationURL stripParams & fragment + PaginationView attributes

  func testRepeatedPageKeysAreReplacedOnceAtTheirFirstPosition() {
    XCTAssertEqual(
      PaginationURL.settingPage("4", in: "/items?tag=a&page&tag=b&page=2&page=3#more"),
      "/items?tag=a&page=4&tag=b#more")
    XCTAssertEqual(
      PaginationURL.settingPage(
        "5", in: "/items?page=1&results=2&locate=x&tag=a%2Bb&results=#old",
        param: "results", stripParams: ["locate"], fragment: "table"),
      "/items?page=1&results=5&tag=a%2Bb#table")
  }

  func testPercentEncodedPageAndStripKeysAreMatchedWhileUnrelatedSpellingIsPreserved() {
    XCTAssertEqual(
      PaginationURL.settingPage("3", in: "/items?%70age=2&x=a#r"),
      "/items?page=3&x=a#r")
    XCTAssertEqual(
      PaginationURL.settingPage("4", in: "/items?%70age=2&page=9&%78=a%2Bb#r"),
      "/items?page=4&%78=a%2Bb#r")
    XCTAssertEqual(
      PaginationURL.settingPage(
        "2",
        in: "/items?%6cocate=abc&%70age=1&keep=1",
        param: "page",
        stripParams: ["locate"]),
      "/items?page=2&keep=1")
    XCTAssertEqual(
      PaginationURL.resolvingPage(
        "1",
        baseURL: "/items?%70age=2&loc%61te=z&%78=a#r",
        currentURL: "",
        param: "page",
        stripParams: ["locate"],
        canonicalPage: "1"),
      "/items?%78=a#r")
    XCTAssertEqual(
      PaginationURL.resolvingPage(
        "1",
        baseURL: "/items?%70age=2#r",
        currentURL: "",
        param: "page",
        canonicalPage: "1"),
      "/items#r")
  }

  func testSubrowRequiresAnExpandedParentOnTheCurrentPage() {
    let expanded = ["run-1", "run-10"]
    func visible(_ parent: String?, on page: [String]) -> Bool {
      TableView.isSubrowVisible(parentID: parent, visibleParentIDs: page, expandedParentIDs: expanded)
    }
    XCTAssertTrue(visible("run-1", on: ["run-1"]))
    XCTAssertFalse(visible("run-1", on: ["run-10"]))
    XCTAssertTrue(visible("run-1", on: ["group", "run-1"]))
    XCTAssertFalse(visible("run-2", on: ["run-2"]))
    XCTAssertFalse(visible(nil, on: ["run-1"]))
  }

  func testPaginationURLStripsSupersededParamsAndReplacesFragment() {
    XCTAssertEqual(
      PaginationURL.settingPage(
        "1",
        in: "/threads/42?locate=abc&filter=x#old",
        param: "locutions",
        stripParams: ["locate"],
        fragment: "locutions"),
      "/threads/42?filter=x&locutions=1#locutions")

    // Stripping the only existing query parameter leaves no stray leading '&'.
    XCTAssertEqual(
      PaginationURL.settingPage(
        "1",
        in: "/threads/42?locate=abc",
        param: "locutions",
        stripParams: ["locate"],
        fragment: "locutions"),
      "/threads/42?locutions=1#locutions")

    // Updates an existing target parameter in place while stripping multiple superseded keys.
    XCTAssertEqual(
      PaginationURL.settingPage(
        "3",
        in: "/threads/42?locate=a&locutions=2&locate=b&cursor=9&keep=1",
        param: "locutions",
        stripParams: ["locate", "cursor"],
        fragment: "locutions"),
      "/threads/42?locutions=3&keep=1#locutions")

    // Exact key match only: substring/prefix keys survive; bare stripped keys are removed.
    XCTAssertEqual(
      PaginationURL.settingPage(
        "2",
        in: "/threads/42?relocate=1&locate_id=2&locate&keep=1",
        param: "locutions",
        stripParams: ["locate"]),
      "/threads/42?relocate=1&locate_id=2&keep=1&locutions=2")

    // Nil or empty fragment preserves any existing URL fragment.
    XCTAssertEqual(
      PaginationURL.settingPage("2", in: "/records?page=1#results", fragment: nil),
      "/records?page=2#results")
    XCTAssertEqual(
      PaginationURL.settingPage("2", in: "/records?page=1#results", fragment: ""),
      "/records?page=2#results")
    XCTAssertEqual(
      PaginationURL.settingPage("2", in: "/records/1#old", param: "entries", fragment: "#"),
      "/records/1?entries=2#old")

    // Leading '#' on fragment is normalized; no-query URLs still attach query and fragment.
    XCTAssertEqual(
      PaginationURL.settingPage("2", in: "/records/1#old", param: "entries", fragment: "#record-entries"),
      "/records/1?entries=2#record-entries")
    XCTAssertEqual(
      PaginationURL.settingPage("2", in: "/records/1", param: "", fragment: "record-mentioned-by"),
      "/records/1?page=2#record-mentioned-by")
  }

  func testPaginationViewEmitsStripAndFragmentDataAttributes() throws {
    let custom = try XCTUnwrap(
      PaginationView(
        currentPage: 2,
        totalPages: 5,
        queryParam: "locutions",
        stripParams: ["locate", "", "cursor"],
        fragment: "#locutions"
      ).build() as? DOM.Element)
    XCTAssertEqual(attribute("data-page-param", of: custom), "locutions")
    XCTAssertEqual(attribute("data-page-strip", of: custom), "locate,cursor")
    XCTAssertEqual(attribute("data-page-fragment", of: custom), "locutions")

    let accordion = try XCTUnwrap(
      PaginationView(
        currentPage: 1,
        totalPages: 3,
        queryParam: "entries-page",
        fragment: "record-entries"
      ).build() as? DOM.Element)
    XCTAssertEqual(attribute("data-page-param", of: accordion), "entries-page")
    XCTAssertNil(attribute("data-page-strip", of: accordion))
    XCTAssertEqual(attribute("data-page-fragment", of: accordion), "record-entries")

    let plain = try XCTUnwrap(PaginationView(currentPage: 1, totalPages: 3).build() as? DOM.Element)
    XCTAssertEqual(attribute("data-page-param", of: plain), "page")
    XCTAssertNil(attribute("data-page-strip", of: plain))
    XCTAssertNil(attribute("data-page-fragment", of: plain))
    XCTAssertNil(attribute("data-page-base-url", of: plain))
    XCTAssertNil(attribute("data-page-canonical", of: plain))
  }

  func testPaginationViewEmitsBaseURLAndCanonicalPageAttributes() throws {
    let instancePager = try XCTUnwrap(
      PaginationView(
        currentPage: 2,
        totalPages: 2,
        previousUrl: "/mission-control/madrigals/bibliographic/M/revisions/R?instance=1",
        baseURL: "/mission-control/madrigals/bibliographic/M/revisions/R",
        canonicalPage: 2,
        queryParam: "instance"
      ).build() as? DOM.Element)
    XCTAssertEqual(
      attribute("data-page-base-url", of: instancePager),
      "/mission-control/madrigals/bibliographic/M/revisions/R")
    XCTAssertEqual(attribute("data-page-canonical", of: instancePager), "2")
    XCTAssertEqual(attribute("data-page-param", of: instancePager), "instance")

    let emptyBase = try XCTUnwrap(
      PaginationView(currentPage: 1, totalPages: 2, baseURL: "", canonicalPage: 0).build() as? DOM.Element)
    XCTAssertNil(attribute("data-page-base-url", of: emptyBase))
    XCTAssertNil(attribute("data-page-canonical", of: emptyBase))
  }

  func testPaginationURLResolvingPageUsesBaseURLAndCanonicalPage() {
    let sharpenURL = "https://gnorium.com/mission-control/madrigals/bibliographic/M/revisions/R/sharpen"
    let baseURL = "/mission-control/madrigals/bibliographic/M/revisions/R"

    // Typing an earlier instance on a Sharpen route targets the canonical revision base URL, not /sharpen.
    XCTAssertEqual(
      PaginationURL.resolvingPage(
        "1", baseURL: baseURL, currentURL: sharpenURL, param: "instance", canonicalPage: "2"),
      "/mission-control/madrigals/bibliographic/M/revisions/R?instance=1")

    // Typing the canonical latest instance omits the redundant query parameter.
    XCTAssertEqual(
      PaginationURL.resolvingPage(
        "2", baseURL: baseURL, currentURL: "\(baseURL)?instance=1", param: "instance", canonicalPage: "2"),
      baseURL)

    // Canonical page resolution preserves unrelated query parameters and applies fragments.
    XCTAssertEqual(
      PaginationURL.resolvingPage(
        "2", baseURL: "\(baseURL)?filter=active&locate=x&instance=1#old",
        currentURL: sharpenURL, param: "instance", stripParams: ["locate"], fragment: "#diff", canonicalPage: "2"),
      "\(baseURL)?filter=active#diff")

    // Without baseURL, resolvingPage falls back to currentURL.
    XCTAssertEqual(
      PaginationURL.resolvingPage("3", baseURL: nil, currentURL: "/items?tag=a&page=1"),
      "/items?tag=a&page=3")
    XCTAssertEqual(
      PaginationURL.resolvingPage("3", baseURL: "", currentURL: "/items?tag=a&page=1"),
      "/items?tag=a&page=3")
  }

  func testTEIViewEditablePagesEmitExactRenderedBasisAttributes() throws {
    let surface1 =
      #"<surface n="1" ulx="0" uly="0" lrx="1000" lry="1400"><graphic url="https://web-tests.invalid/iiif/1/full/max/0/default.jpg"/></surface>"#
    let tei = #"""
      <TEI>
      <facsimile>\#(surface1)</facsimile>
      <text><body>
      <pb n="1" facs="https://web-tests.invalid/iiif/1/full/max/0/default.jpg"/>
      <p>First line<lb/></p>
      <pb n="2" facs="https://web-tests.invalid/iiif/2/full/max/0/default.jpg"/>
      <p>Second line<lb/></p>
      </body></text></TEI>
      """#
    let parsedPages = TEIRenderer.pages(in: tei)
    let parsedSurfaces = TEIFacsimile.surfaces(of: parsedPages, in: tei)
    XCTAssertEqual(parsedPages.count, 2)
    XCTAssertEqual(parsedSurfaces, [surface1, ""])

    let editableRoot = TEIView(teiXml: tei, editable: true).build()
    let editForms = elements(in: editableRoot).filter { attribute("class", of: $0) == "tei-page-edit" }
    XCTAssertEqual(editForms.count, 2)
    XCTAssertEqual(attribute("data-rendered-markup", of: editForms[0]), parsedPages[0].markup)
    XCTAssertEqual(attribute("data-rendered-surface", of: editForms[0]), surface1)
    XCTAssertEqual(attribute("data-rendered-markup", of: editForms[1]), parsedPages[1].markup)
    XCTAssertEqual(attribute("data-rendered-surface", of: editForms[1]), "")

    let readOnlyRoot = TEIView(teiXml: tei, editable: false).build()
    let readOnlyEditForms = elements(in: readOnlyRoot).filter { attribute("class", of: $0) == "tei-page-edit" }
    XCTAssertTrue(readOnlyEditForms.isEmpty)
  }

  // MARK: - Digit count & shared boxWidthCSS

  func testPaginationViewInitialDigitCountAvoidsEmDashUTF8Inflation() throws {
    XCTAssertEqual(PaginationView.decimalDigits(of: -5), 1)
    XCTAssertEqual(PaginationView.decimalDigits(of: 0), 1)
    XCTAssertEqual(PaginationView.decimalDigits(of: 1), 1)
    XCTAssertEqual(PaginationView.decimalDigits(of: 9), 1)
    XCTAssertEqual(PaginationView.decimalDigits(of: 10), 2)
    XCTAssertEqual(PaginationView.decimalDigits(of: 99), 2)
    XCTAssertEqual(PaginationView.decimalDigits(of: 100), 3)
    XCTAssertEqual(PaginationView.decimalDigits(of: 999), 3)
    XCTAssertEqual(PaginationView.decimalDigits(of: 1000), 4)
    XCTAssertEqual(PaginationView.decimalDigits(of: 10_000), 5)

    // Unknown total "—" on page 1 must size to 1 digit, NOT "—".utf8.count == 3.
    let unknownPage1 = PaginationView(
      currentPage: 1, totalPages: 1, size: .medium, kind: "artifact", totalDisplay: "—"
    ).build()
    let input1 = try XCTUnwrap(elements(in: unknownPage1).first { $0.tag == "input" })
    XCTAssertEqual(attribute("size", of: input1), "1")
    XCTAssertEqual(
      attribute("style", of: input1),
      "--page-box-width: \(PaginationView.boxWidthCSS(digitCount: 1, size: .medium))")

    // Unknown total "—" starting on page 361 uses decimalDigits(of: 361) == 3.
    let unknownPage361 = PaginationView(
      currentPage: 361, totalPages: 361, size: .medium, kind: "artifact", totalDisplay: "—"
    ).build()
    let input361 = try XCTUnwrap(elements(in: unknownPage361).first { $0.tag == "input" })
    XCTAssertEqual(attribute("size", of: input361), "3")
    XCTAssertEqual(
      attribute("style", of: input361),
      "--page-box-width: \(PaginationView.boxWidthCSS(digitCount: 3, size: .medium))")

    // Unknown total "—" starting on page 1250 uses decimalDigits(of: 1250) == 4.
    let unknownPage1250 = PaginationView(
      currentPage: 1250, totalPages: 1250, size: .medium, kind: "artifact", totalDisplay: "—"
    ).build()
    let input1250 = try XCTUnwrap(elements(in: unknownPage1250).first { $0.tag == "input" })
    XCTAssertEqual(attribute("size", of: input1250), "4")
    XCTAssertEqual(
      attribute("style", of: input1250),
      "--page-box-width: \(PaginationView.boxWidthCSS(digitCount: 4, size: .medium))")

    // Known numeric totals and multi-byte Unicode scalar displays count scalars, not UTF-8 bytes.
    let numeric1000 = PaginationView(currentPage: 1, totalPages: 1000, size: .medium).build()
    let input1000 = try XCTUnwrap(elements(in: numeric1000).first { $0.tag == "input" })
    XCTAssertEqual(attribute("size", of: input1000), "4")
    XCTAssertEqual(
      attribute("style", of: input1000),
      "--page-box-width: \(PaginationView.boxWidthCSS(digitCount: 4, size: .medium))")

    let arabicIndic = PaginationView(
      currentPage: 1, totalPages: 1000, size: .medium, totalDisplay: "١٠٠٠"
    ).build()
    let inputArabic = try XCTUnwrap(elements(in: arabicIndic).first { $0.tag == "input" })
    XCTAssertEqual(attribute("size", of: inputArabic), "4")

    // boxWidthCSS handles all sizes and clamps non-positive digit counts to 1ch.
    XCTAssertEqual(
      PaginationView.boxWidthCSS(digitCount: 0, size: .medium),
      "calc(1ch + \(spacing8.value) * 2 + \(borderWidthBase.value) * 2)")
    XCTAssertEqual(
      PaginationView.boxWidthCSS(digitCount: 4, size: .large),
      "calc(4ch + \(ButtonView.ButtonSize.large.padding.value) * 2 + \(borderWidthBase.value) * 2)")
    XCTAssertEqual(
      PaginationView.boxWidthCSS(digitCount: 3, size: .normal),
      "calc(3ch + \(spacing8.value) * 2 + \(borderWidthBase.value) * 2 + \(spacing4.value))")
  }

  // MARK: - TEI logical geometry, RTL reversals, & vertical writing-mode preservation

  func testTEIViewPrintedRuleAndSiblingsUseLogicalGeometryAndRTLReversals() throws {
    let tei = #"""
      <TEI><text><body>
      <pb n="1" facs="https://web-tests.invalid/iiif/1"/>
      <p>Before<lb/></p>
      <milestone unit="section" rend="rule align(right)" style="inline-size:10em"/>
      <space quantity="2" unit="lines"/>
      <space dim="vertical" quantity="-0.5" unit="em"/>
      <p>After<lb/></p>
      </body></text></TEI>
      """#
    let (root, rawCSS) = try capture { TEIView(teiXml: tei, writingMode: "vertical-lr").build() }
    let css = compactCSS(rawCSS)
    let rules = css.components(separatedBy: "}")

    // Preserve scoped vertical writing-mode attribute and CSS intact.
    XCTAssertEqual(attribute("data-writing-mode", of: root), "vertical-lr")
    XCTAssertTrue(
      css.contains(
        "[data-writing-mode='vertical-lr'] .tei-page-text:not([data-type-area='true'])")
        && css.contains("writing-mode:vertical-lr"),
      css)
    XCTAssertTrue(
      css.contains(
        "[data-writing-mode='vertical-rl'] .tei-page-text:not([data-type-area='true'])")
        && css.contains("writing-mode:vertical-rl"),
      css)
    let horizontalResetBlock = try XCTUnwrap(
      rules.first { $0.contains("[data-writing-mode] .tei-page-raw") },
      "Missing [data-writing-mode] .tei-page-raw rule in CSS: \(css)")
    XCTAssertTrue(horizontalResetBlock.contains("writing-mode:horizontal-tb"), horizontalResetBlock)
    XCTAssertTrue(horizontalResetBlock.contains("[data-writing-mode] .tei-page-translation"), horizontalResetBlock)
    XCTAssertTrue(horizontalResetBlock.contains("[data-writing-mode] .tei-empty"), horizontalResetBlock)

    // .tei-rule uses logical block-size/inline-size/border-block-start-*.
    let ruleBlock = try XCTUnwrap(rules.first { $0.contains(".tei-rule{") })
    XCTAssertTrue(ruleBlock.contains("block-size:0"), ruleBlock)
    XCTAssertTrue(ruleBlock.contains("inline-size:100%"), ruleBlock)
    XCTAssertTrue(ruleBlock.contains("border-block-start-width:\(borderWidthBase.value)"), ruleBlock)
    XCTAssertTrue(ruleBlock.contains("border-block-start-style:solid"), ruleBlock)
    XCTAssertTrue(ruleBlock.contains("border-block-start-color:currentcolor"), ruleBlock)
    XCTAssertFalse(ruleBlock.contains("height:0"), ruleBlock)
    XCTAssertFalse(ruleBlock.contains("border-top"), ruleBlock)

    // .tei-rule has :dir(rtl) reversals for both align(right) and align(left).
    let ruleStart = try XCTUnwrap(rules.first { $0.contains(".tei-rule[data-rend~='align(right)']:dir(rtl)") })
    XCTAssertTrue(ruleStart.contains(".tei-rule[data-rend~='align(left)']"), ruleStart)
    XCTAssertTrue(ruleStart.contains("margin-inline-start:0"), ruleStart)
    XCTAssertTrue(ruleStart.contains("margin-inline-end:auto"), ruleStart)

    let ruleEnd = try XCTUnwrap(rules.first { $0.contains(".tei-rule[data-rend~='align(left)']:dir(rtl)") })
    XCTAssertTrue(ruleEnd.contains(".tei-rule[data-rend~='align(right)']"), ruleEnd)
    XCTAssertTrue(ruleEnd.contains("margin-inline-start:auto"), ruleEnd)
    XCTAssertTrue(ruleEnd.contains("margin-inline-end:0"), ruleEnd)

    // Sibling .tei-box has :dir(rtl) reversals for both align(right) and align(left).
    let boxStart = try XCTUnwrap(rules.first { $0.contains(".tei-box[data-rend~='align(right)']:dir(rtl)") })
    XCTAssertTrue(boxStart.contains(".tei-box[data-rend~='align(left)']"), boxStart)
    XCTAssertTrue(boxStart.contains("align-self:flex-start"), boxStart)
    XCTAssertTrue(boxStart.contains("margin-inline-start:0"), boxStart)
    XCTAssertTrue(boxStart.contains("margin-inline-end:auto"), boxStart)

    let boxEnd = try XCTUnwrap(rules.first { $0.contains(".tei-box[data-rend~='align(left)']:dir(rtl)") })
    XCTAssertTrue(boxEnd.contains(".tei-box[data-rend~='align(right)']"), boxEnd)
    XCTAssertTrue(boxEnd.contains("align-self:flex-end"), boxEnd)
    XCTAssertTrue(boxEnd.contains("margin-inline-start:auto"), boxEnd)
    XCTAssertTrue(boxEnd.contains("margin-inline-end:0"), boxEnd)

    // Sibling .tei-document-boundary uses logical inline-size + border-block-start.
    let boundary = try XCTUnwrap(rules.first { $0.contains(".tei-document-boundary{") })
    XCTAssertTrue(boundary.contains("inline-size:100%"), boundary)
    XCTAssertTrue(boundary.contains("block-size:0"), boundary)
    XCTAssertTrue(boundary.contains("border-block-start:"), boundary)
    XCTAssertFalse(boundary.contains("width:100%"), boundary)
    XCTAssertFalse(boundary.contains("border-top"), boundary)

    // Sibling .tei-space emits logical block-size for positive gaps and margin-block-start for negative gaps.
    let spaces = elements(in: root).filter { attribute("class", of: $0) == "tei-space" }
    XCTAssertEqual(spaces.count, 2)
    XCTAssertEqual(attribute("style", of: spaces[0]), "block-size: 2lh;")
    XCTAssertEqual(attribute("style", of: spaces[1]), "margin-block-start: -0.5em;")
  }

  func testButtonViewDecorativeIconPassesPointerEventsToOwningControl() throws {
    let (_, buttonRawCSS) = try capture {
      PaginationView(
        currentPage: 36, totalPages: 154, size: .medium, showControls: true, kind: "artifact",
        previousDisabled: false, nextDisabled: false
      ).build()
    }
    let buttonCSS = compactCSS(buttonRawCSS)
    let buttonRules = buttonCSS.components(separatedBy: "}")
    let buttonIconRule = try XCTUnwrap(
      buttonRules.first { $0.contains(".button-view .button-icon{") && $0.contains("display:flex") },
      "Missing .button-view .button-icon layout rule")
    XCTAssertTrue(buttonIconRule.contains("pointer-events:none"), buttonIconRule)

    let (_, linkRawCSS) = try capture {
      ButtonView(
        icon: ChevronRightIconView(size: ButtonView.ButtonSize.small.iconSize),
        weight: .subtle, size: .small, url: "/next", ariaLabel: "Next page", borderRadius: .circle
      ).build()
    }
    let linkCSS = compactCSS(linkRawCSS)
    let linkRules = linkCSS.components(separatedBy: "}")
    let linkIconRule = try XCTUnwrap(
      linkRules.first { $0.contains(".button-view .button-icon{") && $0.contains("display:flex") },
      "Missing link .button-view .button-icon layout rule")
    XCTAssertTrue(linkIconRule.contains("pointer-events:none"), linkIconRule)
  }
}
