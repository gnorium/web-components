import CSSBuilder
import DOMBuilder
import HTMLBuilder
import WebTypes
import XCTest
import XMLUtilities
@testable import WebComponents

/// Regression tests for vertical TEI table scrolling & logical inline sizing,
/// vertical display-line `transform-origin` rules with `.tei-page-translation`
/// horizontal restoration, and preservation of physical 3×3 facsimile grid invariants.
final class TEIVerticalLayoutTests: XCTestCase {
  private struct CSSRuleEntry {
    let index: Int
    let selectors: [String]
    let body: String
    let declarations: [String: String]
  }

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
      .replacingOccurrences(of: ", ", with: ",")
  }

  private func cssRules(in rawCSS: String) -> [CSSRuleEntry] {
    let compact = compactCSS(rawCSS)
    var index = 0
    return compact.components(separatedBy: "}").compactMap { raw in
      let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
      guard let brace = trimmed.firstIndex(of: "{") else { return nil }
      let header = trimmed[..<brace].trimmingCharacters(in: .whitespacesAndNewlines)
      let body = String(trimmed[trimmed.index(after: brace)...]).trimmingCharacters(in: .whitespacesAndNewlines)
      let selectors = header.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
      var declarations: [String: String] = [:]
      for part in body.split(separator: ";") {
        let decl = part.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !decl.isEmpty, let colon = decl.firstIndex(of: ":") else { continue }
        let property = String(decl[..<colon]).trimmingCharacters(in: .whitespacesAndNewlines)
        let value = String(decl[decl.index(after: colon)...]).trimmingCharacters(in: .whitespacesAndNewlines)
        declarations[property] = value
      }
      defer { index += 1 }
      return CSSRuleEntry(index: index, selectors: selectors, body: body, declarations: declarations)
    }
  }

  private func rule(matchingSelector selector: String, in rules: [CSSRuleEntry]) -> CSSRuleEntry? {
    rules.last { $0.selectors.contains(selector) }
  }

  private var contentsTableTEI: String {
    #"""
      <TEI><text xml:lang="zho"><body>
        <pb n="1" facs="https://web-tests.invalid/iiif/1"/>
        <table type="contents">
          <row>
            <cell><p>卷一<lb/></p></cell>
            <cell><p>序 <pc style="letter-spacing:1.2em">.\#u{2002}.\#u{2002}.</pc><lb/></p></cell>
            <cell><p>一<lb/></p></cell>
          </row>
        </table>
      </body></text></TEI>
      """#
  }

  // MARK: - Group 1: Vertical TEI Table Scrolling

  func testVerticalTableScrollUsesLogicalInlineBoundsAndVerticalAxis() throws {
    for mode in ["vertical-rl", "vertical-lr"] {
      let (root, rawCSS) = try capture { TEIView(teiXml: contentsTableTEI, writingMode: mode).build() }
      XCTAssertEqual(attribute("data-writing-mode", of: root), mode)

      let all = elements(in: root)
      XCTAssertTrue(
        all.contains { (attribute("class", of: $0) ?? "").split(separator: " ").contains("tei-table-scroll") },
        "Expected .tei-table-scroll container in rendered \(mode) TEIView")

      let rules = cssRules(in: rawCSS)

      // Base `.tei-table-scroll` uses logical inline bounds and horizontal-tb default scroll axes.
      let baseRule = try XCTUnwrap(
        rule(matchingSelector: ".tei-view .tei-table-scroll", in: rules),
        "Missing base .tei-table-scroll rule")
      XCTAssertEqual(baseRule.declarations["max-inline-size"], "100%")
      XCTAssertEqual(baseRule.declarations["min-inline-size"], "0")
      XCTAssertEqual(baseRule.declarations["flex-shrink"], "0")
      XCTAssertEqual(baseRule.declarations["overflow-x"], "auto")
      XCTAssertEqual(baseRule.declarations["overflow-y"], "hidden")
      XCTAssertNil(baseRule.declarations["max-width"], "Physical max-width breaks vertical table inline bounds")
      XCTAssertNil(baseRule.declarations["min-width"], "Physical min-width breaks vertical table inline bounds")

      // Vertical writing modes (on root `.tei-view` or vertical `.tei-page-translation`)
      // swap scroll axis to Y so overflowing rows scroll along the inline axis.
      let verticalRule = try XCTUnwrap(
        rule(matchingSelector: ".tei-view[data-writing-mode^='vertical'] .tei-table-scroll", in: rules),
        "Missing vertical table-scroll override for \(mode)")
      XCTAssertEqual(
        Set(verticalRule.selectors),
        [
          ".tei-view[data-writing-mode^='vertical'] .tei-table-scroll",
          ".tei-view .tei-page-translation[data-writing-mode^='vertical'] .tei-table-scroll",
        ])
      XCTAssertEqual(verticalRule.declarations["overflow-x"], "hidden")
      XCTAssertEqual(verticalRule.declarations["overflow-y"], "auto")
      XCTAssertGreaterThan(verticalRule.index, baseRule.index)

      // Horizontal translation layers inside vertical documents restore horizontal
      // scrolling without overriding vertical translation layers.
      let translationRule = try XCTUnwrap(
        rule(
          matchingSelector:
            ".tei-view[data-writing-mode^='vertical'] .tei-page-translation:not([data-writing-mode^='vertical']) .tei-table-scroll",
          in: rules),
        "Missing .tei-page-translation:not([data-writing-mode^='vertical']) .tei-table-scroll horizontal scroll restoration")
      XCTAssertEqual(translationRule.declarations["overflow-x"], "auto")
      XCTAssertEqual(translationRule.declarations["overflow-y"], "hidden")
      XCTAssertGreaterThan(translationRule.index, verticalRule.index)
    }
  }

  // MARK: - Group 2: Contents Table Logical Inline Sizing

  func testContentsTableAndNarrowColumnsUseLogicalInlineSize() throws {
    let (root, rawCSS) = try capture { TEIView(teiXml: contentsTableTEI, writingMode: "vertical-rl").build() }
    let tables = elements(in: root).filter { $0.tag == "table" }
    XCTAssertEqual(tables.count, 1)
    XCTAssertEqual(attribute("data-table-type", of: tables[0]), "contents")

    let rules = cssRules(in: rawCSS)

    let contentsTableRule = try XCTUnwrap(
      rule(matchingSelector: ".tei-view .tei-table[data-table-type='contents']", in: rules),
      "Missing .tei-table[data-table-type='contents'] rule")
    XCTAssertEqual(contentsTableRule.declarations["inline-size"], "100%")
    XCTAssertNil(contentsTableRule.declarations["width"], "Contents table must use inline-size, not physical width")

    let narrowTdSelector =
      ".tei-view .tei-table[data-table-type='contents'] td:not(:last-child):not(:has(> .tei-line-leadered))"
    let narrowThSelector =
      ".tei-view .tei-table[data-table-type='contents'] th:not(:last-child):not(:has(> .tei-line-leadered))"
    let narrowColumnsRule = try XCTUnwrap(
      rule(matchingSelector: narrowTdSelector, in: rules),
      "Missing narrow contents-table column rule")
    XCTAssertEqual(Set(narrowColumnsRule.selectors), [narrowTdSelector, narrowThSelector])
    XCTAssertEqual(narrowColumnsRule.declarations["inline-size"], "0")
    XCTAssertNil(narrowColumnsRule.declarations["width"], "Narrow contents columns must use inline-size: 0, not physical width")
  }

  // MARK: - Group 3: Vertical Display-Line Transform Origins

  func testVerticalDisplayLineTransformOriginsAndTranslationRestoration() throws {
    let verticalTEI = #"""
      <TEI><text xml:lang="zho"><body>
        <pb n="1" facs="https://web-tests.invalid/iiif/1"/>
        <p rend="align(center)" style="transform:scale(1.2)">標題<lb/></p>
      </body></text></TEI>
      """#
    let translationTEI = #"""
      <TEI><text xml:lang="eng"><body>
        <pb n="1" facs="https://web-tests.invalid/iiif/1"/>
        <p rend="align(right)" style="transform:scale(1.1)">Title<lb/></p>
      </body></text></TEI>
      """#
    let translatedPage = try XCTUnwrap(TEIRenderer.pages(in: translationTEI).first)
    let service = TEIView.serviceID(ofFacsimile: "https://web-tests.invalid/iiif/1")
    let translation = TEIView.Translation(language: "eng", pages: [service: .init(page: translatedPage)])

    let (root, rawCSS) = try capture {
      TEIView(teiXml: verticalTEI, translation: translation, writingMode: "vertical-rl").build()
    }
    XCTAssertEqual(attribute("data-writing-mode", of: root), "vertical-rl")
    XCTAssertTrue(
      elements(in: root).contains { attribute("data-layer", of: $0) == "translated-rendering" },
      "Expected rendered translation layer alongside vertical document")

    let rules = cssRules(in: rawCSS)

    // Horizontal defaults remain intact.
    let horizontalBase = try XCTUnwrap(rule(matchingSelector: ".tei-view .tei-block[style*='transform:']", in: rules))
    XCTAssertEqual(horizontalBase.declarations["transform-origin"], "0 50%")
    XCTAssertEqual(
      rule(matchingSelector: ".tei-view .tei-block[style*='transform:']:dir(rtl)", in: rules)?.declarations["transform-origin"],
      "100% 50%")
    XCTAssertEqual(
      rule(
        matchingSelector: ".tei-view .tei-block[style*='transform:'][data-rend~='align(center)']",
        in: rules)?.declarations["transform-origin"],
      "50% 50%")

    // Vertical writing modes (on root `.tei-view` or vertical `.tei-page-translation`)
    // map inline-start -> `50% 0`, inline-end / RTL -> `50% 100%`, center -> `50% 50%`.
    var maxVerticalRuleIndex = -1
    for prefix in [
      ".tei-view[data-writing-mode^='vertical'] .tei-block[style*='transform:']",
      ".tei-view .tei-page-translation[data-writing-mode^='vertical'] .tei-block[style*='transform:']",
    ] {
      let startRule = try XCTUnwrap(rule(matchingSelector: prefix, in: rules), "Missing vertical base origin for \(prefix)")
      XCTAssertEqual(startRule.declarations["transform-origin"], "50% 0")
      XCTAssertGreaterThan(startRule.index, horizontalBase.index)

      let rtlRule = try XCTUnwrap(rule(matchingSelector: "\(prefix):dir(rtl)", in: rules))
      XCTAssertEqual(rtlRule.declarations["transform-origin"], "50% 100%")
      XCTAssertGreaterThan(rtlRule.index, startRule.index)

      for centerSuffix in ["[data-rend~='align(center)']", "[style*='text-align:center']"] {
        let centerRule = try XCTUnwrap(rule(matchingSelector: "\(prefix)\(centerSuffix)", in: rules))
        XCTAssertEqual(centerRule.declarations["transform-origin"], "50% 50%")
        XCTAssertGreaterThan(centerRule.index, rtlRule.index)
        maxVerticalRuleIndex = max(maxVerticalRuleIndex, centerRule.index)
      }

      for endSuffix in ["[data-rend~='align(right)']", "[style*='text-align:right']", "[style*='text-align:end']"] {
        let endRule = try XCTUnwrap(rule(matchingSelector: "\(prefix)\(endSuffix)", in: rules))
        XCTAssertEqual(endRule.declarations["transform-origin"], "50% 100%")
        XCTAssertGreaterThan(endRule.index, startRule.index)
        maxVerticalRuleIndex = max(maxVerticalRuleIndex, endRule.index)
      }

      for leftSuffix in [
        "[data-rend~='align(left)']",
        "[style*='text-align:left']",
        "[style*='text-align:end']:dir(rtl)",
      ] {
        let leftRule = try XCTUnwrap(rule(matchingSelector: "\(prefix)\(leftSuffix)", in: rules))
        XCTAssertEqual(leftRule.declarations["transform-origin"], "50% 0")
        XCTAssertGreaterThan(leftRule.index, startRule.index)
        maxVerticalRuleIndex = max(maxVerticalRuleIndex, leftRule.index)
      }
    }

    // Horizontal `.tei-page-translation` layers restore horizontal transform origins
    // after all vertical rules without matching vertical translation layers.
    let transPrefix =
      ".tei-view[data-writing-mode^='vertical'] .tei-page-translation:not([data-writing-mode^='vertical']) .tei-block[style*='transform:']"

    let transStart = try XCTUnwrap(rule(matchingSelector: transPrefix, in: rules))
    XCTAssertEqual(transStart.declarations["transform-origin"], "0 50%")
    XCTAssertGreaterThan(transStart.index, maxVerticalRuleIndex)

    let transRTL = try XCTUnwrap(rule(matchingSelector: "\(transPrefix):dir(rtl)", in: rules))
    XCTAssertEqual(transRTL.declarations["transform-origin"], "100% 50%")
    XCTAssertGreaterThan(transRTL.index, transStart.index)

    for centerSuffix in ["[data-rend~='align(center)']", "[style*='text-align:center']"] {
      let transCenter = try XCTUnwrap(rule(matchingSelector: "\(transPrefix)\(centerSuffix)", in: rules))
      XCTAssertEqual(transCenter.declarations["transform-origin"], "50% 50%")
      XCTAssertGreaterThan(transCenter.index, transRTL.index)
    }

    for endSuffix in ["[data-rend~='align(right)']", "[style*='text-align:right']", "[style*='text-align:end']"] {
      let transEnd = try XCTUnwrap(rule(matchingSelector: "\(transPrefix)\(endSuffix)", in: rules))
      XCTAssertEqual(transEnd.declarations["transform-origin"], "100% 50%")
      XCTAssertGreaterThan(transEnd.index, transStart.index)
    }

    for leftSuffix in [
      "[data-rend~='align(left)']",
      "[style*='text-align:left']",
      "[style*='text-align:end']:dir(rtl)",
    ] {
      let transLeft = try XCTUnwrap(rule(matchingSelector: "\(transPrefix)\(leftSuffix)", in: rules))
      XCTAssertEqual(transLeft.declarations["transform-origin"], "0 50%")
      XCTAssertGreaterThan(transLeft.index, transRTL.index)
    }
  }

  // MARK: - Group 4: Physical 3×3 Facsimile Grid Invariants

  func testPhysicalFacsimileGridInvariantsPreserved() throws {
    let tei = #"""
      <TEI><teiHeader><encodingDesc><tagsDecl>
        <rendition xml:id="text-block" scheme="css" selector="text">font-size:20px;inline-size:44em;block-size:55.9em;margin:3em</rendition>
      </tagsDecl></encodingDesc></teiHeader>
      <text xml:lang="mnc-Mong"><body>
        <pb n="1" facs="https://web-tests.invalid/iiif/1"/>
        <table type="contents"><row><cell><p>ᠮᠠᠨᠵᡠ<lb/></p></cell><cell><p>1<lb/></p></cell></row></table>
        <note place="margin-left"><p>Margin<lb/></p></note>
      </body></text></TEI>
      """#
    let (root, rawCSS) = try capture { TEIView(teiXml: tei, writingMode: "vertical-lr").build() }
    XCTAssertEqual(attribute("data-writing-mode", of: root), "vertical-lr")

    let rules = cssRules(in: rawCSS)

    // Root `.tei-view` and `.tei-page-text[data-type-area='true']` remain horizontal-tb.
    for entry in rules where entry.body.contains("writing-mode:vertical-") {
      for sel in entry.selectors {
        XCTAssertNotEqual(sel, ".tei-view[data-writing-mode='vertical-lr']")
        XCTAssertNotEqual(sel, ".tei-view[data-writing-mode='vertical-rl']")
        XCTAssertFalse(
          sel.hasSuffix(".tei-page-text[data-type-area='true']"),
          "3x3 facsimile grid container must remain horizontal-tb: \(sel)")
      }
    }

    // Physical 3x3 facsimile grid container retains physical width/min-width/min-height.
    let gridRule = try XCTUnwrap(
      rules.first { $0.selectors == [".tei-view .tei-page-text[data-type-area='true']:not([data-reflow='true'] *)"] })
    XCTAssertEqual(gridRule.declarations["display"], "grid")
    XCTAssertEqual(gridRule.declarations["width"], "max-content")
    XCTAssertEqual(gridRule.declarations["min-width"], "calc(var(--tei-page-width) * 1em)")
    XCTAssertEqual(gridRule.declarations["min-height"], "calc(var(--tei-page-height) * 1em)")
    XCTAssertNil(gridRule.declarations["inline-size"])
    XCTAssertNil(gridRule.declarations["min-inline-size"])
    XCTAssertNil(gridRule.declarations["min-block-size"])

    // `.tei-text-block` inside the 3x3 grid retains physical width and min-height.
    let textBlockRule = try XCTUnwrap(
      rules.first {
        $0.selectors == [".tei-view .tei-page-text[data-type-area='true']:not([data-reflow='true'] *) > .tei-text-block"]
      })
    XCTAssertEqual(textBlockRule.declarations["grid-area"], "type-area")
    XCTAssertEqual(textBlockRule.declarations["width"], "calc(var(--tei-type-area-measure) * 1em)")
    XCTAssertEqual(textBlockRule.declarations["min-height"], "calc(var(--tei-type-area-height) * 1em)")
    XCTAssertNil(textBlockRule.declarations["inline-size"])
    XCTAssertNil(textBlockRule.declarations["min-block-size"])

    // Vertical Reflow-OFF `.tei-text-block` constrains column height and expands horizontally freely.
    let verticalTextBlockRule = try XCTUnwrap(
      rules.first {
        $0.selectors == [
          ".tei-view[data-writing-mode^='vertical'] .tei-page-text[data-type-area='true']:not([data-reflow='true'] *) > .tei-text-block"
        ]
      },
      "Missing vertical facsimile .tei-text-block dimension override"
    )
    XCTAssertEqual(verticalTextBlockRule.declarations["height"], "calc(var(--tei-type-area-height) * 1em)")
    XCTAssertEqual(verticalTextBlockRule.declarations["min-height"], "0")
    XCTAssertEqual(verticalTextBlockRule.declarations["width"], "auto")
    XCTAssertEqual(verticalTextBlockRule.declarations["min-width"], "calc(var(--tei-type-area-measure) * 1em)")
    XCTAssertGreaterThan(verticalTextBlockRule.index, textBlockRule.index)
  }

  // MARK: - Group 5: Vertical Multi-Column Gutter Custom Property

  func testVerticalMultiColumnAppliesEncodedGapToRowGapAndPreservesReflow() throws {
    let tei = #"""
      <TEI><text xml:lang="lzh"><body>
        <pb n="1" facs="https://web-tests.invalid/iiif/1"/>
        <div style="column-gap:2.5em">
          <cb/><p>天地<lb/></p>
          <cb/><p>玄黃<lb/></p>
        </div>
      </body></text></TEI>
      """#
    for mode in ["vertical-rl", "vertical-lr"] {
      let (root, rawCSS) = try capture { TEIView(teiXml: tei, writingMode: mode).build() }
      let all = elements(in: root)
      let columnsEl = try XCTUnwrap(
        all.first { (attribute("class", of: $0) ?? "").split(separator: " ").contains("tei-columns") }
      )
      XCTAssertEqual(attribute("data-tei-column-group", of: columnsEl), "1")
      XCTAssertEqual(attribute("style", of: columnsEl), "--tei-column-gap:2.5em;")

      let rules = cssRules(in: rawCSS)

      // Reflow base `.tei-columns` keeps its own flex gap independent of `--tei-column-gap`.
      let reflowBaseRule = try XCTUnwrap(rule(matchingSelector: ".tei-view .tei-columns", in: rules))
      XCTAssertEqual(reflowBaseRule.declarations["display"], "flex")
      XCTAssertEqual(reflowBaseRule.declarations["gap"], "var(--spacing-16)")
      XCTAssertNil(reflowBaseRule.declarations["row-gap"])
      XCTAssertNil(reflowBaseRule.declarations["column-gap"])

      // `.tei-column` resets `--tei-column-gap` so nested grids never inherit an outer gap.
      let columnResetRule = try XCTUnwrap(rule(matchingSelector: ".tei-view .tei-column", in: rules))
      XCTAssertEqual(columnResetRule.declarations["--tei-column-gap"], "initial")

      // Horizontal Reflow-OFF grid applies `--tei-column-gap` to `column-gap`.
      let horizontalGridRule = try XCTUnwrap(
        rule(matchingSelector: ".tei-view .tei-page-text:not([data-reflow='true'] *) .tei-columns", in: rules)
      )
      XCTAssertEqual(horizontalGridRule.declarations["grid-auto-flow"], "column")
      XCTAssertEqual(horizontalGridRule.declarations["column-gap"], "var(--tei-column-gap,var(--spacing-32))")
      XCTAssertEqual(horizontalGridRule.declarations["row-gap"], "var(--spacing-32)")

      // Vertical Reflow-OFF grid switches to `grid-auto-flow: row` and routes `--tei-column-gap` to `row-gap`.
      let verticalGridRule = try XCTUnwrap(
        rule(
          matchingSelector:
            ".tei-view[data-writing-mode^='vertical'] .tei-page-text:not([data-reflow='true'] *) .tei-columns",
          in: rules
        )
      )
      XCTAssertEqual(verticalGridRule.declarations["grid-auto-flow"], "row")
      XCTAssertEqual(verticalGridRule.declarations["row-gap"], "var(--tei-column-gap,var(--spacing-32))")
      XCTAssertEqual(verticalGridRule.declarations["column-gap"], "var(--spacing-32)")
      XCTAssertGreaterThan(verticalGridRule.index, horizontalGridRule.index)

      // Horizontal translation inside vertical view restores `column-gap` for `--tei-column-gap`.
      let translationRestoreRule = try XCTUnwrap(
        rule(
          matchingSelector:
            ".tei-view[data-writing-mode^='vertical'] .tei-page-translation:not([data-writing-mode^='vertical']) .tei-page-text:not([data-reflow='true'] *) .tei-columns",
          in: rules
        )
      )
      XCTAssertEqual(translationRestoreRule.declarations["grid-auto-flow"], "column")
      XCTAssertEqual(translationRestoreRule.declarations["column-gap"], "var(--tei-column-gap,var(--spacing-32))")
      XCTAssertEqual(translationRestoreRule.declarations["row-gap"], "var(--spacing-32)")
      XCTAssertGreaterThan(translationRestoreRule.index, verticalGridRule.index)
    }
  }

  // MARK: - Group 6: Vertical Translations & Typeface Cascade Ordering

  func testVerticalTranslationReflowAndNonTypeAreaRulesApplyWithoutHorizontalOverride() throws {
    let (_, rawCSS) = try capture { TEIView(teiXml: contentsTableTEI).build() }
    let rules = cssRules(in: rawCSS)

    // Reflow `.tei-block` and `.tei-section` cover both root vertical views and vertical translations.
    let reflowVerticalBlock = try XCTUnwrap(
      rule(
        matchingSelector: "[data-reflow='true'] .tei-view .tei-page-translation[data-writing-mode^='vertical'] .tei-block",
        in: rules))
    XCTAssertTrue(
      reflowVerticalBlock.selectors.contains("[data-reflow='true'] .tei-view[data-writing-mode^='vertical'] .tei-block"))
    XCTAssertTrue(
      reflowVerticalBlock.selectors.contains(
        "[data-reflow='true'] .tei-view .tei-page-translation[data-writing-mode^='vertical'] .tei-section"))
    XCTAssertEqual(reflowVerticalBlock.declarations["max-width"], "none")
    XCTAssertEqual(reflowVerticalBlock.declarations["max-inline-size"], "100%")

    // Reflow non-type-area column height limit covers vertical translations too.
    let reflowNonTypeArea = try XCTUnwrap(
      rule(
        matchingSelector:
          "[data-reflow='true'] .tei-view .tei-page-translation[data-writing-mode^='vertical'] .tei-page-text:not([data-type-area='true'])",
        in: rules))
    XCTAssertEqual(reflowNonTypeArea.declarations["max-inline-size"], "var(--tei-reflow-height,none)")

    // Non-type-area facsimile `min-inline-size: 0` covers both vertical views and vertical translations.
    let nonTypeAreaMinInline = try XCTUnwrap(
      rule(
        matchingSelector:
          ".tei-view .tei-page-translation[data-writing-mode^='vertical'] .tei-page-text:not([data-type-area='true']):not([data-reflow='true'] *) > *",
        in: rules))
    XCTAssertTrue(
      nonTypeAreaMinInline.selectors.contains(
        ".tei-view[data-writing-mode^='vertical'] .tei-page-text:not([data-type-area='true']):not([data-reflow='true'] *) > *"))
    XCTAssertEqual(nonTypeAreaMinInline.declarations["min-inline-size"], "0")
  }

  func testTypefaceCascadeOrdersBoxBlockLineAndRunWithoutInversions() throws {
    let (_, rawCSS) = try capture { TEIView(teiXml: contentsTableTEI).build() }
    let rules = cssRules(in: rawCSS)

    // Base `.tei-lang-span` stays in serif to override `:where([lang])`'s UI sans default.
    let langBase = try XCTUnwrap(rule(matchingSelector: ".tei-view .tei-lang-span", in: rules))
    XCTAssertEqual(langBase.declarations["font-family"], "var(--typography-font-serif)")

    // Strictly ascending cascade layers: every block rule follows every box rule,
    // every line rule follows every block rule, and every run rule follows every line rule.
    let boxRoman = try XCTUnwrap(
      rule(matchingSelector: ".tei-view .tei-box:where([data-rend~='roman']) .tei-lang-span", in: rules))
    let boxTypewriter = try XCTUnwrap(
      rule(matchingSelector: ".tei-view .tei-box:where([data-rend~='typewriter']) .tei-line", in: rules))
    let blockItalic = try XCTUnwrap(
      rule(matchingSelector: ".tei-view .tei-block:where([data-rend~='italic']) > .tei-line", in: rules))
    let blockRoman = try XCTUnwrap(
      rule(matchingSelector: ".tei-view .tei-block:where([data-rend~='roman']) .tei-lang-span", in: rules))
    let blockTypewriter = try XCTUnwrap(
      rule(matchingSelector: ".tei-view .tei-block:where([data-rend~='typewriter']) .tei-lang-span", in: rules))
    let lineItalic = try XCTUnwrap(
      rule(matchingSelector: ".tei-view .tei-line[data-rend~='italic']", in: rules))
    let lineItalicLang = try XCTUnwrap(
      rule(matchingSelector: ".tei-view .tei-line:where([data-rend~='italic']) .tei-lang-span", in: rules))
    let lineRoman = try XCTUnwrap(
      rule(matchingSelector: ".tei-view .tei-line[data-rend~='roman']", in: rules))
    let lineRomanLang = try XCTUnwrap(
      rule(matchingSelector: ".tei-view .tei-line:where([data-rend~='roman']) .tei-lang-span", in: rules))
    let runItalic = try XCTUnwrap(
      rule(matchingSelector: ".tei-view .tei-run[data-rend~='italic']", in: rules))
    let runRoman = try XCTUnwrap(
      rule(matchingSelector: ".tei-view .tei-run[data-rend~='roman']", in: rules))

    // Italic inside roman block (both `.tei-line` and nested `.tei-lang-span`).
    XCTAssertGreaterThan(blockItalic.index, boxRoman.index)
    XCTAssertGreaterThan(blockItalic.index, boxTypewriter.index)
    XCTAssertGreaterThan(lineItalic.index, blockRoman.index)
    XCTAssertGreaterThan(lineItalicLang.index, blockRoman.index)
    XCTAssertGreaterThan(lineItalicLang.index, blockTypewriter.index)
    XCTAssertEqual(lineItalic.declarations["font-family"], "var(--typography-font-serif-italic)")
    XCTAssertEqual(lineItalic.declarations["font-style"], "italic")
    XCTAssertEqual(lineItalicLang.declarations["font-family"], "var(--typography-font-serif-italic)")
    XCTAssertEqual(lineItalicLang.declarations["font-style"], "italic")

    // Roman inside italic block (both `.tei-line` and nested `.tei-lang-span`).
    XCTAssertGreaterThan(lineRoman.index, blockItalic.index)
    XCTAssertGreaterThan(lineRomanLang.index, blockItalic.index)
    XCTAssertEqual(lineRoman.declarations["font-family"], "var(--typography-font-serif)")
    XCTAssertEqual(lineRoman.declarations["font-style"], "normal")
    XCTAssertEqual(lineRomanLang.declarations["font-family"], "var(--typography-font-serif)")
    XCTAssertEqual(lineRomanLang.declarations["font-style"], "normal")

    // Runs follow lines.
    XCTAssertGreaterThan(runItalic.index, lineRoman.index)
    XCTAssertGreaterThan(runRoman.index, lineItalic.index)
  }
}
