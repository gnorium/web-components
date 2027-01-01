import CSSBuilder
import DOMBuilder
import DiffEngine
import HTMLBuilder
import WebTypes
import XCTest
@testable import WebComponents

/// Ligatures only where the print has them (user, 2026-10-31): every TEI view and every rendered diff turns
/// off optional typographic ligatures while preserving contextual alternates (`calt`), re-enables
/// `common-ligatures` for Arabic/Persian/Urdu/Armenian, and turns on marked ligatures explicitly.
final class LigatureStyleTests: XCTestCase {
  private func css(_ build: () -> DOM.Node) -> String {
    HTMLGlobalStyle.collecting { _ = build() }.currentStyleSheets().map(\.css).joined(separator: "\n")
  }

  func testTheFaceSLigaturesAreOffAndAMarkedOneIsOn() {
    let tei = css { TEIView(teiXml: ##"<TEI><text><body><p>a <g ref="#ct">ct</g> fi</p></body></text></TEI>"##).build() }
    XCTAssertTrue(
      tei.contains("no-common-ligatures no-discretionary-ligatures no-historical-ligatures"),
      tei)
    XCTAssertFalse(tei.contains("font-variant-ligatures:none") || tei.contains("font-variant-ligatures: none"), tei)
    XCTAssertTrue(tei.contains(":lang(ar)") && tei.contains(":lang(fa)") && tei.contains(":lang(ur)") && tei.contains(":lang(hy)"), tei)
    XCTAssertTrue(tei.contains("common-ligatures discretionary-ligatures"), tei)
    XCTAssertFalse(tei.contains("data-service-id]:not"), tei)

    let diff = css {
      DiffView(.rendered(
        old: [DiffEngine.RenderedLine(tokens: [.init(text: "fi")], opensBlock: true, role: "")],
        new: [DiffEngine.RenderedLine(tokens: [.init(text: "fi")], opensBlock: true, role: "")]
      )).build()
    }
    XCTAssertTrue(
      diff.contains("no-common-ligatures no-discretionary-ligatures no-historical-ligatures"),
      diff)
    XCTAssertFalse(diff.contains("font-variant-ligatures:none") || diff.contains("font-variant-ligatures: none"), diff)
    XCTAssertTrue(diff.contains(":lang(ar)") && diff.contains(":lang(hy)"), diff)
    XCTAssertTrue(diff.contains("common-ligatures discretionary-ligatures"), diff)
  }
}
