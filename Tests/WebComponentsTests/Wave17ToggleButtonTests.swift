import CSSBuilder
import DesignTokens
import DOMBuilder
import HTMLBuilder
import WebTypes
import XCTest
@testable import WebComponents

/// Wave 17 (WP-17C, Audit #21 Findings #6 & #13):
/// Verifies SSR root-attribute invariants for `ToggleButtonView` and its
/// wrappers (`MarkdownToggleButtonView`, `RawToggleButtonView`).
///
/// The `[data-toggle-button="true"]` marker lives directly on the component's
/// root element—with zero matching strict descendants—so fragment hydration
/// (`ToggleButtonHydration.hydrate(in:)`) must check the supplied root itself
/// before scanning descendants.
final class Wave17ToggleButtonTests: XCTestCase {
  private func render(_ build: () -> DOM.Node) throws -> (root: DOM.Element, css: String) {
    var node: DOM.Node?
    let sheets = HTMLGlobalStyle.collecting { node = build() }.currentStyleSheets()
    return (try XCTUnwrap(node as? DOM.Element), sheets.map(\.css).joined(separator: "\n"))
  }

  private func attribute(_ name: String, in element: DOM.Element) -> String? {
    element.attributes.first { $0.0 == name }?.1
  }

  private func hasClass(_ className: String, in element: DOM.Element) -> Bool {
    guard let classes = attribute("class", in: element) else { return false }
    return classes.split(whereSeparator: \.isWhitespace).contains(Substring(className))
  }

  private func strictDescendants(of element: DOM.Element) -> [DOM.Element] {
    var found: [DOM.Element] = []
    for child in element.children {
      if let childElement = child as? DOM.Element {
        found.append(childElement)
        found.append(contentsOf: strictDescendants(of: childElement))
      }
    }
    return found
  }

  func testToggleButtonRootCarriesToggleMarkerWithNoNestedToggleDescendants() throws {
    let (unpressed, _) = try render {
      ToggleButtonView(
        label: "Markdown",
        icon: Optional<DOM.Node>.none,
        modelValue: false,
        class: "sample-toggle"
      ).build()
    }
    XCTAssertEqual(unpressed.tag, "div")
    XCTAssertEqual(attribute("data-toggle-button", in: unpressed), "true")
    XCTAssertEqual(attribute("data-pressed", in: unpressed), "false")
    XCTAssertEqual(attribute("data-full-width", in: unpressed), "false")
    XCTAssertEqual(attribute("data-indicate-selection", in: unpressed), "true")
    XCTAssertNil(attribute("data-toggle-hydrated", in: unpressed))
    XCTAssertTrue(hasClass("toggle-button-view", in: unpressed))
    XCTAssertTrue(hasClass("sample-toggle", in: unpressed))

    let unpressedDescendants = strictDescendants(of: unpressed)
    XCTAssertTrue(
      unpressedDescendants.allSatisfy { attribute("data-toggle-button", in: $0) == nil },
      "data-toggle-button must live on the toggle root itself, not on strict descendants"
    )
    let unpressedButton = try XCTUnwrap(unpressedDescendants.first { $0.tag == "button" })
    XCTAssertEqual(attribute("aria-pressed", in: unpressedButton), "false")

    let (pressed, _) = try render {
      ToggleButtonView(
        label: "Markdown",
        icon: Optional<DOM.Node>.none,
        modelValue: true,
        fullWidth: true,
        class: "sample-toggle"
      ).build()
    }
    XCTAssertEqual(attribute("data-toggle-button", in: pressed), "true")
    XCTAssertEqual(attribute("data-pressed", in: pressed), "true")
    XCTAssertEqual(attribute("data-full-width", in: pressed), "true")
    XCTAssertNil(attribute("data-toggle-hydrated", in: pressed))
    let pressedButton = try XCTUnwrap(strictDescendants(of: pressed).first { $0.tag == "button" })
    XCTAssertEqual(attribute("aria-pressed", in: pressedButton), "true")
  }

  func testMarkdownAndRawToggleButtonViewsExposeRootToggleMarker() throws {
    let (markdownOff, _) = try render {
      MarkdownToggleButtonView(class: "locution-markdown-toggle").build()
    }
    XCTAssertEqual(markdownOff.tag, "div")
    XCTAssertEqual(attribute("data-toggle-button", in: markdownOff), "true")
    XCTAssertEqual(attribute("data-pressed", in: markdownOff), "false")
    XCTAssertEqual(attribute("title", in: markdownOff), "Markdown")
    XCTAssertNil(attribute("data-toggle-hydrated", in: markdownOff))
    XCTAssertTrue(hasClass("toggle-button-view", in: markdownOff))
    XCTAssertTrue(hasClass("markdown-toggle-button-view", in: markdownOff))
    XCTAssertTrue(hasClass("locution-markdown-toggle", in: markdownOff))
    let markdownOffDescendants = strictDescendants(of: markdownOff)
    XCTAssertTrue(
      markdownOffDescendants.allSatisfy { attribute("data-toggle-button", in: $0) == nil },
      "MarkdownToggleButtonView must carry data-toggle-button on its root element only"
    )
    let markdownOffButton = try XCTUnwrap(markdownOffDescendants.first { $0.tag == "button" })
    XCTAssertEqual(attribute("aria-pressed", in: markdownOffButton), "false")
    XCTAssertEqual(attribute("aria-label", in: markdownOffButton), "Markdown")

    let (markdownOn, _) = try render {
      MarkdownToggleButtonView(pressed: true, class: "locution-markdown-toggle").build()
    }
    XCTAssertEqual(attribute("data-toggle-button", in: markdownOn), "true")
    XCTAssertEqual(attribute("data-pressed", in: markdownOn), "true")
    let markdownOnButton = try XCTUnwrap(strictDescendants(of: markdownOn).first { $0.tag == "button" })
    XCTAssertEqual(attribute("aria-pressed", in: markdownOnButton), "true")

    let (rawOff, _) = try render {
      RawToggleButtonView(class: "computorium-session-raw-toggle").build()
    }
    XCTAssertEqual(rawOff.tag, "div")
    XCTAssertEqual(attribute("data-toggle-button", in: rawOff), "true")
    XCTAssertEqual(attribute("data-pressed", in: rawOff), "false")
    XCTAssertEqual(attribute("title", in: rawOff), "Raw")
    XCTAssertNil(attribute("data-toggle-hydrated", in: rawOff))
    XCTAssertTrue(hasClass("toggle-button-view", in: rawOff))
    XCTAssertTrue(hasClass("raw-toggle-button-view", in: rawOff))
    XCTAssertTrue(hasClass("computorium-session-raw-toggle", in: rawOff))
    let rawOffDescendants = strictDescendants(of: rawOff)
    XCTAssertTrue(
      rawOffDescendants.allSatisfy { attribute("data-toggle-button", in: $0) == nil },
      "RawToggleButtonView must carry data-toggle-button on its root element only"
    )
    let rawOffButton = try XCTUnwrap(rawOffDescendants.first { $0.tag == "button" })
    XCTAssertEqual(attribute("aria-pressed", in: rawOffButton), "false")
    XCTAssertEqual(attribute("aria-label", in: rawOffButton), "Raw")
  }

  func testToggleButtonVariantsShareOneStylesheetKeyedByDataAttributes() throws {
    let off = try render {
      ToggleButtonView(label: "A", icon: Optional<DOM.Node>.none, modelValue: false).build()
    }
    let on = try render {
      ToggleButtonView(label: "B", icon: Optional<DOM.Node>.none, modelValue: true, fullWidth: true).build()
    }
    XCTAssertEqual(off.css, on.css)
    XCTAssertTrue(off.css.contains("[data-pressed='false']"))
    XCTAssertTrue(off.css.contains("[data-pressed='true']"))
  }
}
