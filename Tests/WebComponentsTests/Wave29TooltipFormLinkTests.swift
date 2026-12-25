import CSSBuilder
import DOMBuilder
import DesignTokens
import Foundation
import HTMLBuilder
import WebTypes
import XCTest
@testable import WebComponents

/// Wave 29 (WP-29D, Audit #35 Findings #10, #15, #17, #24, #27):
/// Verifies interactive popover/link tooltip semantics (`TooltipView`),
/// built-in `<label for>` binding and semibold token usage (`TextAreaView`,
/// `TextInputView`), and `noopener noreferrer` on explicit new-tab links
/// (`LinkView`, `MenuItemView`).
final class Wave29TooltipFormLinkTests: XCTestCase {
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
    var found: [DOM.Element] = [element]
    for child in element.children {
      if let childElement = child as? DOM.Element {
        found.append(contentsOf: descendants(of: childElement))
      }
    }
    return found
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

  // MARK: - Finding #10: Interactive tooltip & popover ARIA semantics

  func testTooltipWithLinkBubbleUsesGroupRoleAndInteractiveData() throws {
    let (root, _) = try capture {
      TooltipView(placement: .topStart, font: .mono) {
        LinkView(url: "https://example.com/record/1") { "00000000-0000-0000-0000-000000000001" }
      } content: {
        IconView(icon: { size in InfoIconView(size: size) }, iconLabel: "Identifier", size: lineHeightSmall22)
      }.build()
    }

    let content = try XCTUnwrap(descendants(of: root).first { hasClass("tooltip-content", in: $0) })

    XCTAssertEqual(attribute("data-interactive", in: root), "true")
    XCTAssertEqual(attribute("data-interactive", in: content), "true")
    XCTAssertEqual(attribute("role", in: content), "group")
    XCTAssertNotEqual(attribute("role", in: content), "tooltip")
  }

  func testPopoverAppearanceTooltipUsesGroupRoleWithoutOuterButtonRole() throws {
    let (root, _) = try capture {
      TooltipView(
        placement: .topStart,
        appearance: .popover,
        bubble: {
          div {
            LinkView(url: "/acts/1") { "Act 1" }
          }
        },
        content: {
          ButtonView(label: "Related acts", type: .button)
        }
      ).build()
    }

    let content = try XCTUnwrap(descendants(of: root).first { hasClass("tooltip-content", in: $0) })

    XCTAssertEqual(attribute("data-appearance", in: root), "popover")
    XCTAssertEqual(attribute("data-interactive", in: root), "true")
    XCTAssertNil(attribute("role", in: root))
    XCTAssertNil(attribute("tabindex", in: root))
    XCTAssertEqual(attribute("data-interactive", in: content), "true")
    XCTAssertEqual(attribute("role", in: content), "group")

    let (textPopoverRoot, _) = try capture {
      TooltipView(tooltip: "Context breakdown", appearance: .popover) {
        span { "Context" }
      }.build()
    }
    let textPopoverContent = try XCTUnwrap(
      descendants(of: textPopoverRoot).first { hasClass("tooltip-content", in: $0) }
    )
    XCTAssertEqual(attribute("data-interactive", in: textPopoverRoot), "true")
    XCTAssertEqual(attribute("data-interactive", in: textPopoverContent), "true")
    XCTAssertEqual(attribute("role", in: textPopoverContent), "group")
  }

  func testPlainTextTooltipKeepsTooltipRoleAndNonInteractiveData() throws {
    let (root, _) = try capture {
      TooltipView(tooltip: "Helpful description", placement: .bottom) {
        IconView(icon: { size in InfoIconView(size: size) }, size: lineHeightSmall22)
      }.build()
    }

    let content = try XCTUnwrap(descendants(of: root).first { hasClass("tooltip-content", in: $0) })

    XCTAssertEqual(attribute("data-interactive", in: root), "false")
    XCTAssertEqual(attribute("data-interactive", in: content), "false")
    XCTAssertEqual(attribute("role", in: content), "tooltip")
  }

  // MARK: - Findings #15 & #27: TextAreaView built-in label `for` & semibold token

  func testTextAreaViewBindsLabelForIdAndUsesSemiBoldToken() throws {
    let (root, rawCSS) = try capture {
      TextAreaView(id: "note", name: "note", label: "Note").build()
    }
    let all = descendants(of: root)

    let labelElement = try XCTUnwrap(all.first { $0.tag == "label" && hasClass("text-area-label-row", in: $0) })
    XCTAssertEqual(attribute("for", in: labelElement), "note")

    let textareaElement = try XCTUnwrap(all.first { $0.tag == "textarea" })
    XCTAssertEqual(attribute("id", in: textareaElement), "note")

    let css = compactCSS(rawCSS)
    let labelRule = try XCTUnwrap(
      css.components(separatedBy: "}").first { $0.contains(".text-area-label-row{") },
      "Missing .text-area-label-row rule in CSS: \(css)"
    )
    XCTAssertTrue(labelRule.contains("font-weight:var(--font-weight-semi-bold)"), labelRule)
    XCTAssertFalse(labelRule.contains("font-weight:600"), labelRule)

    // When `id` is empty, omit dangling `for=""`.
    let (emptyIDRoot, _) = try capture {
      TextAreaView(id: "", name: "note", label: "Note").build()
    }
    let emptyIDLabel = try XCTUnwrap(
      descendants(of: emptyIDRoot).first { $0.tag == "label" && hasClass("text-area-label-row", in: $0) }
    )
    XCTAssertNil(attribute("for", in: emptyIDLabel))
  }

  // MARK: - Finding #27: TextInputView label semibold token

  func testTextInputViewLabelUsesSemiBoldToken() throws {
    let (_, rawCSS) = try capture {
      TextInputView(id: "title", name: "title", label: "Title").build()
    }
    let css = compactCSS(rawCSS)
    let labelRule = try XCTUnwrap(
      css.components(separatedBy: "}").first { $0.contains(".text-input-label-row{") },
      "Missing .text-input-label-row rule in CSS: \(css)"
    )
    XCTAssertTrue(labelRule.contains("font-weight:var(--font-weight-semi-bold)"), labelRule)
    XCTAssertFalse(labelRule.contains("font-weight:600"), labelRule)
  }

  // MARK: - Finding #17: Explicit new-tab links include `noreferrer`

  func testLinkViewNewTabEmitsNoopenerNoreferrer() throws {
    let (newTabLink, _) = try capture {
      LinkView(url: "https://example.com", newTab: true) { "Open in new tab" }.build()
    }
    XCTAssertEqual(attribute("target", in: newTabLink), "_blank")
    XCTAssertEqual(attribute("rel", in: newTabLink), "noopener noreferrer")

    let (externalLink, _) = try capture {
      LinkView(url: "https://example.com", external: true) { "External" }.build()
    }
    XCTAssertEqual(attribute("target", in: externalLink), "_blank")
    XCTAssertEqual(attribute("rel", in: externalLink), "noopener noreferrer")

    let (sameTabLink, _) = try capture {
      LinkView(url: "https://example.com", newTab: false) { "Same tab" }.build()
    }
    XCTAssertNil(attribute("target", in: sameTabLink))
    XCTAssertNil(attribute("rel", in: sameTabLink))
  }

  func testMenuItemViewNewTabEmitsNoopenerNoreferrer() throws {
    let (newTabItem, _) = try capture {
      MenuItemView(
        id: "menu-new-tab",
        value: "open",
        label: "Open",
        url: "https://example.com",
        urlNewTab: true
      ).build()
    }
    XCTAssertEqual(newTabItem.tag, "a")
    XCTAssertEqual(attribute("target", in: newTabItem), "_blank")
    XCTAssertEqual(attribute("rel", in: newTabItem), "noopener noreferrer")

    let (sameTabItem, _) = try capture {
      MenuItemView(
        id: "menu-same-tab",
        value: "same",
        label: "Same",
        url: "https://example.com",
        urlNewTab: false
      ).build()
    }
    XCTAssertEqual(sameTabItem.tag, "a")
    XCTAssertNil(attribute("target", in: sameTabItem))
    XCTAssertNil(attribute("rel", in: sameTabItem))
  }
}
