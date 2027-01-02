import CSSBuilder
import DOMBuilder
import DesignTokens
import Foundation
import HTMLBuilder
import WebTypes
import XCTest
import XMLUtilities
@testable import WebComponents

/// Unit tests covering tooltips, outliner controls, TEI tab stops/lang, diff writing mode, and code blocks:
/// - `CodeBlockView` polite status region & verified copy-outcome contract.
/// - Interactive tooltip & popover `--tooltip-max-height` + vertical scroll.
/// - Disabled-descendant keyboard trigger resolution in `TooltipView`
///   and `ButtonGroupView`.
/// - Unified `TEIView.GlossTabStop` (words, rendered figures/elements, notes).
/// - Document `lang` stamped on `.tei-page-text[data-layer="rendering"]`
///   while preserving `<bdi>` islands and excluding Raw XML & translations.
/// - Inverted tooltip semantic link/tone/focus token remapping without
///   affecting `.popover` surfaces.
/// - `.plain` weight on `OutlinerView` toolbar move arrow buttons.
/// - Script-aware `DiffView(writingMode:)` applying vertical writing mode
///   strictly to `.diff-box[data-writing-mode='...'] > .diff-lines`.
final class TooltipOutlinerTEIAndCodeBlockTests: XCTestCase {
  private struct CSSRuleEntry {
    let index: Int
    let selectors: [String]
    let body: String
    let declarations: [String: String]
  }

  private func capture(_ build: () -> DOM.Node) throws -> (root: DOM.Element, css: String) {
    var node: DOM.Node?
    let sheets = HTMLGlobalStyle.collecting { node = build() }.currentStyleSheets()
    return (try XCTUnwrap(node as? DOM.Element), sheets.map(\.css).joined(separator: "\n"))
  }

  private func attribute(_ name: String, in element: DOM.Element) -> String? {
    element.attributes.first { $0.0 == name }?.1
  }

  private func classList(of element: DOM.Element) -> [String] {
    guard let classes = attribute("class", in: element) else { return [] }
    return classes.split(whereSeparator: \.isWhitespace).map(String.init)
  }

  private func hasClass(_ className: String, in element: DOM.Element) -> Bool {
    classList(of: element).contains(className)
  }

  private func descendants(of element: DOM.Element) -> [DOM.Element] {
    var out: [DOM.Element] = [element]
    for child in element.children {
      if let childElement = child as? DOM.Element {
        out.append(contentsOf: descendants(of: childElement))
      }
    }
    return out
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

  private func mergedDeclarations(matchingSelector selector: String, in rules: [CSSRuleEntry]) -> [String: String] {
    var merged: [String: String] = [:]
    for entry in rules where entry.selectors.contains(selector) {
      for (property, value) in entry.declarations {
        merged[property] = value
      }
    }
    return merged
  }

  // MARK: - Interactive Tooltip & Popover Vertical Scrolling

  func testInteractiveTooltipAndPopoverEmitMaxHeightAndVerticalScrollCSS() throws {
    let (_, rawCSS) = try capture {
      TooltipView(placement: .topStart) {
        LinkView(url: "/acts/1") { "Act 1" }
      } content: {
        IconView(icon: { size in InfoIconView(size: size) }, iconLabel: "Related acts", size: lineHeightSmall22)
      }.build()
    }
    let rules = cssRules(in: rawCSS)

    let scrollRule = try XCTUnwrap(
      rule(matchingSelector: ".tooltip-view .tooltip-content[data-interactive='true'] > .tooltip-body", in: rules),
      "Missing interactive tooltip body scroll rule"
    )
    XCTAssertTrue(
      scrollRule.selectors.contains(".tooltip-view .tooltip-content[data-appearance='popover'] > .tooltip-body"),
      "Popover appearance body must share max-height and vertical scrolling rules"
    )
    XCTAssertEqual(scrollRule.declarations["max-height"], "var(--tooltip-max-height, calc(100dvh - 16px))")
    XCTAssertEqual(scrollRule.declarations["overflow-y"], "auto")
    XCTAssertEqual(scrollRule.declarations["overscroll-behavior"], "contain")
    XCTAssertEqual(scrollRule.declarations["box-sizing"], "border-box")

    let contentRule = try XCTUnwrap(
      rule(matchingSelector: ".tooltip-view .tooltip-content[data-interactive='true']", in: rules),
      "Missing interactive tooltip content wrapper rule"
    )
    XCTAssertNil(
      contentRule.declarations["overflow-y"],
      "Interactive .tooltip-content must keep overflow visible so its ::after arrow is never clipped"
    )
    XCTAssertEqual(contentRule.declarations["padding"], "0px")
  }

  // MARK: - Inverted Tooltip Semantic Token Remapping

  func testInvertedTooltipRemapsLinkGreenRedGrayAndFocusTokens() throws {
    let (_, rawCSS) = try capture {
      TooltipView(placement: .topStart, font: .mono) {
        LinkView(url: "/record/1") { "00000000-0000-0000-0000-000000000001" }
      } content: {
        IconView(icon: { size in InfoIconView(size: size) }, iconLabel: "Identifier", size: lineHeightSmall22)
      }.build()
    }
    let rules = cssRules(in: rawCSS)

    let invertedRule = try XCTUnwrap(
      rule(matchingSelector: ".tooltip-view .tooltip-content:not([data-appearance='popover'])", in: rules),
      "Missing inverted tooltip token remapping rule"
    )
    XCTAssertEqual(invertedRule.declarations["--color-link"], colorLinkInverted.value)
    XCTAssertEqual(invertedRule.declarations["--color-link-hover"], colorLinkInvertedHover.value)
    XCTAssertEqual(invertedRule.declarations["--color-link-active"], colorLinkInvertedActive.value)
    XCTAssertEqual(invertedRule.declarations["--color-link-focus"], colorLinkInvertedFocus.value)
    XCTAssertEqual(invertedRule.declarations["--color-link-visited"], colorLinkInvertedVisited.value)
    XCTAssertEqual(invertedRule.declarations["--color-link-visited-hover"], colorLinkInvertedVisitedHover.value)
    XCTAssertEqual(invertedRule.declarations["--color-link-visited-active"], colorLinkInvertedVisitedActive.value)
    XCTAssertEqual(invertedRule.declarations["--color-green"], colorGreenInverted.value)
    XCTAssertEqual(invertedRule.declarations["--color-green-hover"], colorGreenInvertedHover.value)
    XCTAssertEqual(invertedRule.declarations["--color-green-active"], colorGreenInvertedActive.value)
    XCTAssertEqual(invertedRule.declarations["--color-red"], colorRedInverted.value)
    XCTAssertEqual(invertedRule.declarations["--color-red-hover"], colorRedInvertedHover.value)
    XCTAssertEqual(invertedRule.declarations["--color-red-active"], colorRedInvertedActive.value)
    XCTAssertEqual(invertedRule.declarations["--color-gray"], colorGrayInverted.value)
    XCTAssertEqual(invertedRule.declarations["--color-gray-hover"], colorGrayInvertedHover.value)
    XCTAssertEqual(invertedRule.declarations["--color-gray-active"], colorGrayInvertedActive.value)
    XCTAssertEqual(invertedRule.declarations["--border-color-blue"], colorLinkInvertedFocus.value)
    XCTAssertEqual(invertedRule.declarations["--border-color-blue-focus"], colorLinkInvertedFocus.value)
    XCTAssertEqual(invertedRule.declarations["--outline-color-blue-focus"], colorLinkInvertedFocus.value)
  }

  // MARK: - Disabled-Descendant Trigger Resolution

  func testDisabledButtonInsideActiveTooltipReceivesTabIndexOnWrapperWithoutButtonRole() throws {
    let (group, _) = try capture {
      ButtonGroupView(buttons: [
        ButtonGroupView.ButtonItem(
          value: "commit",
          label: "Commit",
          disabled: true,
          buttonColor: .blue,
          weight: .solid,
          size: .large,
          type: .submit,
          class: "commit-trigger",
          tooltip: "No evidence items ticked.",
          tooltipActive: true
        ),
      ]).build()
    }

    let triggers = descendants(of: group).filter { hasClass("tooltip-trigger", in: $0) }
    XCTAssertEqual(triggers.count, 1, "Disabled button with active tooltip must render exactly one tooltip trigger")
    let trigger = triggers[0]
    XCTAssertEqual(attribute("tabindex", in: trigger), "0")
    XCTAssertNil(
      attribute("role", in: trigger),
      "Wrapper around a disabled button must not advertise role=button"
    )
    XCTAssertEqual(attribute("aria-label", in: trigger), "Commit unavailable: No evidence items ticked.")

    let button = try XCTUnwrap(descendants(of: trigger).first { $0.tag == "button" })
    XCTAssertEqual(attribute("disabled", in: button), "disabled")
  }

  func testDisabledButtonWithInactiveTooltipOrEnabledButtonDoesNotReceiveWrapperTabIndex() throws {
    let (inactiveGroup, _) = try capture {
      ButtonGroupView(buttons: [
        ButtonGroupView.ButtonItem(
          value: "commit",
          label: "Commit",
          disabled: true,
          tooltip: "No evidence items ticked.",
          tooltipActive: false
        ),
      ]).build()
    }
    let inactiveTrigger = try XCTUnwrap(descendants(of: inactiveGroup).first { hasClass("tooltip-trigger", in: $0) })
    XCTAssertNil(attribute("tabindex", in: inactiveTrigger))
    XCTAssertNil(attribute("aria-label", in: inactiveTrigger))

    let (enabledGroup, _) = try capture {
      ButtonGroupView(buttons: [
        ButtonGroupView.ButtonItem(
          value: "commit",
          label: "Commit",
          disabled: false,
          tooltip: "Commit changes",
          tooltipActive: true
        ),
      ]).build()
    }
    let enabledTrigger = try XCTUnwrap(descendants(of: enabledGroup).first { hasClass("tooltip-trigger", in: $0) })
    XCTAssertNil(attribute("tabindex", in: enabledTrigger))
    XCTAssertNil(attribute("role", in: enabledTrigger))

    // Icon-only tooltip without disabled button keeps both tabindex="0" and role="button".
    let (iconTrigger, _) = try capture {
      TooltipView(tooltip: "Information") {
        IconView(icon: { size in InfoIconView(size: size) }, iconLabel: "Info", size: lineHeightSmall22)
      }.build()
    }
    XCTAssertEqual(attribute("tabindex", in: iconTrigger), "0")
    XCTAssertEqual(attribute("role", in: iconTrigger), "button")

    // Descendant explicitly removed from tab order via tabindex="-1" makes wrapper the focus stop.
    let (negTabTrigger, _) = try capture {
      TooltipView(tooltip: "Details") {
        span { "Summary" }.tabindex(-1)
      }.build()
    }
    XCTAssertEqual(attribute("tabindex", in: negTabTrigger), "0")
  }

  // MARK: - CodeBlockView Clipboard Status & Outcome Contract

  func testCodeBlockViewEmitsPoliteCopyStatusAndVerifiedOutcomeContract() throws {
    let (root, rawCSS) = try capture {
      CodeBlockView(language: "swift", codeHTML: "print(1)").build()
    }
    let all = descendants(of: root)
    let status = try XCTUnwrap(all.first { hasClass("code-block-copy-status", in: $0) })
    XCTAssertEqual(attribute("role", in: status), "status")
    XCTAssertEqual(attribute("aria-live", in: status), "polite")
    XCTAssertEqual(attribute("aria-atomic", in: status), "true")

    let header = try XCTUnwrap(all.first { hasClass("code-block-header", in: $0) })
    XCTAssertFalse(
      descendants(of: header).contains { hasClass("code-block-copy-status", in: $0) },
      "Status region should sit outside .code-block-header flex row"
    )

    let rules = cssRules(in: rawCSS)
    let statusRule = try XCTUnwrap(
      rule(matchingSelector: ".code-block-view .code-block-copy-status", in: rules),
      "Missing visually hidden CSS for .code-block-copy-status"
    )
    XCTAssertEqual(statusRule.declarations["position"], "absolute")
    XCTAssertEqual(statusRule.declarations["overflow"], "hidden")

    let ok = CodeBlockView.copyOutcome(succeeded: true)
    XCTAssertTrue(ok.isCopied)
    XCTAssertEqual(ok.buttonAriaLabel, "Copied")
    XCTAssertEqual(ok.statusMessage, "Copied.")
    XCTAssertFalse(ok.shouldSelectCode)

    let failed = CodeBlockView.copyOutcome(succeeded: false)
    XCTAssertFalse(failed.isCopied)
    XCTAssertEqual(failed.buttonAriaLabel, "Copy code")
    XCTAssertEqual(failed.statusMessage, "Could not copy automatically. Text selected to copy manually.")
    XCTAssertTrue(failed.shouldSelectCode)
  }

  // MARK: - TEIView Unified GlossTabStop (Figure-Only, Mixed Order, Translator Notes)

  func testFigureOnlyTEIPageAssignsTabIndexZeroToFirstFigure() throws {
    let imageURL = "https://web-tests.invalid/iiif/wave47-fig/full/max/0/default.jpg"
    let tei = """
      <TEI xmlns="http://www.tei-c.org/ns/1.0">
        <facsimile><surface n="1" ulx="0" uly="0" lrx="1000" lry="1000">
          <graphic url="\(imageURL)" width="1000px" height="1000px"/>
          <zone xml:id="z-fig-1" type="figure" ulx="100" uly="100" lrx="400" lry="400"/>
          <zone xml:id="z-fig-2" type="figure" ulx="500" uly="500" lrx="800" lry="800"/>
        </surface></facsimile>
        <text xml:lang="fr"><body>
          <pb n="1" facs="\(imageURL)"/>
          <figure facs="#z-fig-1"><graphic url="/calibration-figures/z-fig-1.svg" mimeType="image/svg+xml"/></figure>
          <figure facs="#z-fig-2"><figDesc>Woodcut device</figDesc></figure>
        </body></text>
      </TEI>
      """

    let (root, _) = try capture { TEIView(teiXml: tei, glossURL: "/gloss").build() }
    let figures = descendants(of: root).filter { $0.tag == "figure" && hasClass("tei-figure", in: $0) }
    XCTAssertEqual(figures.count, 2)
    XCTAssertEqual(attribute("role", in: figures[0]), "button")
    XCTAssertEqual(attribute("tabindex", in: figures[0]), "0")
    XCTAssertEqual(attribute("aria-haspopup", in: figures[0]), "dialog")
    XCTAssertNotNil(attribute("data-gloss-element", in: figures[0]))

    XCTAssertEqual(attribute("role", in: figures[1]), "button")
    XCTAssertEqual(attribute("tabindex", in: figures[1]), "-1")

    // Strictly one tab stop in the page rendering layer.
    let zeroStops = descendants(of: root).filter { attribute("tabindex", in: $0) == "0" }
    XCTAssertEqual(zeroStops.count, 1)
  }

  func testMixedFigureAndWordTEIPageAssignsSingleTabStopInRenderedOrder() throws {
    let imageURL = "https://web-tests.invalid/iiif/wave47-mixed/full/max/0/default.jpg"
    let figureFirstTEI = """
      <TEI xmlns="http://www.tei-c.org/ns/1.0">
        <facsimile><surface n="1" ulx="0" uly="0" lrx="1000" lry="1000">
          <graphic url="\(imageURL)" width="1000px" height="1000px"/>
          <zone xml:id="z-fig" type="figure" ulx="100" uly="100" lrx="400" lry="300"/>
        </surface></facsimile>
        <text xml:lang="en"><body>
          <pb n="1" facs="\(imageURL)"/>
          <figure facs="#z-fig"><graphic url="/calibration-figures/z-fig.svg" mimeType="image/svg+xml"/></figure>
          <p><lb/><w>First</w> <w>second</w></p>
        </body></text>
      </TEI>
      """
    let (figFirstRoot, _) = try capture { TEIView(teiXml: figureFirstTEI, glossURL: "/gloss").build() }
    let figFirstEl = try XCTUnwrap(descendants(of: figFirstRoot).first { $0.tag == "figure" })
    let figFirstWords = descendants(of: figFirstRoot).filter { hasClass("tei-word", in: $0) }
    XCTAssertEqual(attribute("tabindex", in: figFirstEl), "0")
    XCTAssertFalse(figFirstWords.isEmpty)
    for word in figFirstWords {
      XCTAssertEqual(attribute("tabindex", in: word), "-1")
    }

    let wordFirstTEI = """
      <TEI xmlns="http://www.tei-c.org/ns/1.0">
        <facsimile><surface n="1" ulx="0" uly="0" lrx="1000" lry="1000">
          <graphic url="\(imageURL)" width="1000px" height="1000px"/>
          <zone xml:id="z-fig" type="figure" ulx="100" uly="400" lrx="400" lry="700"/>
        </surface></facsimile>
        <text xml:lang="en"><body>
          <pb n="1" facs="\(imageURL)"/>
          <p><lb/><w>First</w> <w>second</w></p>
          <figure facs="#z-fig"><graphic url="/calibration-figures/z-fig.svg" mimeType="image/svg+xml"/></figure>
        </body></text>
      </TEI>
      """
    let (wordFirstRoot, _) = try capture { TEIView(teiXml: wordFirstTEI, glossURL: "/gloss").build() }
    let wordFirstWords = descendants(of: wordFirstRoot).filter { hasClass("tei-word", in: $0) }
    let wordFirstFig = try XCTUnwrap(descendants(of: wordFirstRoot).first { $0.tag == "figure" })
    XCTAssertEqual(wordFirstWords.count, 2)
    XCTAssertEqual(attribute("tabindex", in: wordFirstWords[0]), "0")
    XCTAssertEqual(attribute("tabindex", in: wordFirstWords[1]), "-1")
    XCTAssertEqual(attribute("tabindex", in: wordFirstFig), "-1")
  }

  func testTranslatedLayerWithMultipleTranslatorNotesAssignsSingleInitialTabStop() throws {
    let imageURL = "https://web-tests.invalid/iiif/wave47-notes/full/max/0/default.jpg"
    let sourceTEI = """
      <TEI xmlns="http://www.tei-c.org/ns/1.0"><text xml:lang="it"><body>
        <pb n="1" facs="\(imageURL)"/>
        <p xml:id="s1">Uno</p>
        <p xml:id="s2">Due</p>
      </body></text></TEI>
      """
    let translatedTEI = """
      <TEI xmlns="http://www.tei-c.org/ns/1.0"><text xml:lang="en"><body>
        <pb n="1" facs="\(imageURL)"/>
        <p corresp="#s1">One</p>
        <p corresp="#s2">Two</p>
      </body></text></TEI>
      """
    let translatedPage = try XCTUnwrap(TEIRenderer.pages(in: translatedTEI).first)
    let service = TEIView.serviceID(ofFacsimile: imageURL)
    let translation = TEIView.Translation(
      language: "en",
      pages: [service: .init(page: translatedPage, notes: ["#s1": "First note", "#s2": "Second note"])]
    )

    let (root, _) = try capture {
      TEIView(teiXml: sourceTEI, translation: translation, glossURL: "/gloss").build()
    }
    let noted = descendants(of: root).filter { hasClass("tei-noted", in: $0) }
    XCTAssertEqual(noted.count, 2)
    XCTAssertEqual(attribute("tabindex", in: noted[0]), "0")
    XCTAssertEqual(attribute("tabindex", in: noted[1]), "-1")
  }

  // MARK: - TEIView Document Language on Rendering Layer

  func testTEIViewSetsLangOnRenderingLayerOnlyAndPreservesBidiIslandsAndTranslation() throws {
    let imageURL = "https://web-tests.invalid/iiif/wave47-lang/full/max/0/default.jpg"
    let frenchTEI = """
      <TEI xmlns="http://www.tei-c.org/ns/1.0">
        <text xml:lang="fr"><body>
          <pb n="1" facs="\(imageURL)"/>
          <p><w>Bonjour</w> <foreign xml:lang="ar"><w>مرحبا</w></foreign></p>
        </body></text>
      </TEI>
      """
    let englishTEI = """
      <TEI xmlns="http://www.tei-c.org/ns/1.0">
        <text xml:lang="en"><body>
          <pb n="1" facs="\(imageURL)"/>
          <p>Hello world</p>
        </body></text>
      </TEI>
      """
    let translatedPage = try XCTUnwrap(TEIRenderer.pages(in: englishTEI).first)
    let service = TEIView.serviceID(ofFacsimile: imageURL)
    let translation = TEIView.Translation(language: "en", pages: [service: .init(page: translatedPage)])

    let (root, _) = try capture {
      TEIView(teiXml: frenchTEI, translation: translation, glossURL: "/gloss").build()
    }
    let all = descendants(of: root)

    let renderingLayer = try XCTUnwrap(
      all.first { hasClass("tei-page-text", in: $0) && attribute("data-layer", in: $0) == "rendering" }
    )
    XCTAssertEqual(attribute("lang", in: renderingLayer), "fr")

    let rawLayer = try XCTUnwrap(
      all.first { hasClass("tei-page-raw", in: $0) && attribute("data-layer", in: $0) == "markup" }
    )
    XCTAssertNil(attribute("lang", in: rawLayer), "Raw XML must stay outside source document language boundary")

    let translationLayer = try XCTUnwrap(
      all.first { hasClass("tei-page-translation", in: $0) && attribute("data-layer", in: $0) == "translated-rendering" }
    )
    XCTAssertEqual(attribute("lang", in: translationLayer), "en")

    let arabicBdi = try XCTUnwrap(all.first { $0.tag == "bdi" && hasClass("tei-lang-span", in: $0) })
    XCTAssertEqual(attribute("lang", in: arabicBdi), "ar")
    XCTAssertEqual(attribute("dir", in: arabicBdi), "auto")

    // Unspecified document language omits empty `lang`.
    let untaggedTEI = """
      <TEI xmlns="http://www.tei-c.org/ns/1.0">
        <text><body><pb n="1" facs="\(imageURL)"/><p>Plain</p></body></text>
      </TEI>
      """
    let (untaggedRoot, _) = try capture { TEIView(teiXml: untaggedTEI).build() }
    let untaggedRendering = try XCTUnwrap(
      descendants(of: untaggedRoot).first {
        hasClass("tei-page-text", in: $0) && attribute("data-layer", in: $0) == "rendering"
      }
    )
    XCTAssertNil(attribute("lang", in: untaggedRendering))
  }

  // MARK: - OutlinerView Toolbar Move Buttons Use Plain Weight

  func testOutlinerToolbarMoveButtonsUsePlainWeightWithZeroQuiet() throws {
    let (root, _) = try capture {
      OutlinerView(
        id: "test-tree",
        label: "Testaments",
        nodes: [
          OutlinerView.Node(id: "n1", label: "Testament 1") { _ in
            span { "Testament 1" }
          },
        ],
        name: "arrangement"
      ).build()
    }
    let moves = try XCTUnwrap(descendants(of: root).first { hasClass("outliner-toolbar-moves", in: $0) })
    let buttons = descendants(of: moves).filter { $0.tag == "button" }
    XCTAssertEqual(buttons.count, 4)
    for button in buttons {
      XCTAssertEqual(attribute("data-weight", in: button), "plain")
      XCTAssertTrue(hasClass("button-weight-plain", in: button))
      XCTAssertFalse(hasClass("button-weight-quiet", in: button))
    }

    // Standalone refusal template alert must render boxed (not inline borderless).
    let feedbackTemplate = try XCTUnwrap(
      descendants(of: root).first { hasClass("outliner-feedback-template", in: $0) })
    let templateAlert = try XCTUnwrap(
      descendants(of: feedbackTemplate).first { hasClass("alert-view", in: $0) })
    XCTAssertTrue(hasClass("alert-red", in: templateAlert))
    XCTAssertFalse(hasClass("alert-inline", in: templateAlert))
    let dismissBtn = try XCTUnwrap(
      descendants(of: templateAlert).first { hasClass("alert-dismiss", in: $0) })
    XCTAssertEqual(attribute("data-size", in: dismissBtn), "large")
  }

  // MARK: - DiffView Vertical Writing Mode

  func testDiffViewVerticalWritingModeScopesWritingModeToDiffLinesAndKeepsLabelHorizontal() throws {
    for mode in ["vertical-rl", "vertical-lr"] {
      let (root, rawCSS) = try capture {
        DiffView(
          .passage(old: "甲\n乙", new: "甲\n丙"),
          label: "Gold → transcript:",
          writingMode: mode
        ).build()
      }

      let label = try XCTUnwrap(descendants(of: root).first { hasClass("diff-label-view", in: $0) })
      let box = try XCTUnwrap(descendants(of: root).first { hasClass("diff-box", in: $0) })
      XCTAssertEqual(attribute("data-writing-mode", in: box), mode)
      XCTAssertNil(attribute("data-writing-mode", in: root))
      XCTAssertFalse(
        descendants(of: box).contains { hasClass("diff-label-view", in: $0) },
        "DiffLabelView must remain outside .diff-box so labels stay horizontal"
      )
      XCTAssertEqual(label.tag, "span")

      let rules = cssRules(in: rawCSS)
      let writingModeDecls = mergedDeclarations(
        matchingSelector: ".diff-view .diff-box[data-writing-mode='\(mode)'] > .diff-lines",
        in: rules
      )
      XCTAssertEqual(writingModeDecls["writing-mode"], mode)
      XCTAssertEqual(writingModeDecls["block-size"], "max-content")
      XCTAssertEqual(writingModeDecls["min-block-size"], "100%")
      XCTAssertEqual(writingModeDecls["max-inline-size"], size256.value)
      XCTAssertTrue(
        mergedDeclarations(matchingSelector: ".diff-view", in: rules)["writing-mode"] == nil,
        "Root .diff-view must remain horizontal so DiffLabelView stays horizontal"
      )
    }

    // Default nil or horizontal writingMode omits `data-writing-mode`.
    let (defaultRoot, _) = try capture {
      DiffView(.passage(old: "a", new: "b"), label: "Gold → transcript:").build()
    }
    let defaultBox = try XCTUnwrap(descendants(of: defaultRoot).first { hasClass("diff-box", in: $0) })
    XCTAssertNil(attribute("data-writing-mode", in: defaultBox))

    let (horizRoot, _) = try capture {
      DiffView(.passage(old: "a", new: "b"), label: "Gold → transcript:", writingMode: "horizontal-tb").build()
    }
    let horizBox = try XCTUnwrap(descendants(of: horizRoot).first { hasClass("diff-box", in: $0) })
    XCTAssertNil(attribute("data-writing-mode", in: horizBox))
  }
}
