import CSSBuilder
import DOMBuilder
import HTMLBuilder
import WebTypes
import XCTest
@testable import WebComponents

final class ControlRenderingTests: XCTestCase {
  private func elements(_ node: DOM.Node) -> [DOM.Element] {
    if let element = node as? DOM.Element {
      return [element] + element.children.flatMap(elements)
    }
    if let fragment = node as? DOM.DocumentFragment {
      return fragment.children.flatMap(elements)
    }
    return []
  }

  private func attribute(_ name: String, on element: DOM.Element) -> String? {
    element.attributes.first { $0.0 == name }?.1
  }

  func testReadOnlyAndRequiredAreIndependentOnPasswordAndCheckboxFields() throws {
    for readOnly in [true, false] {
      for required in [true, false] {
        let form = FormView(title: "Account", action: "/account", fields: [
          .init(name: "password", label: "Password", type: .password, required: required, readOnly: readOnly),
          .init(name: "terms", label: "Terms", type: .checkbox, value: "true", required: required, readOnly: readOnly),
        ])
        let inputs = elements(form.build()).filter { $0.tag == "input" }
        for type in ["password", "checkbox"] {
          let field = try XCTUnwrap(inputs.first { attribute("type", on: $0) == type })
          XCTAssertEqual(attribute("disabled", on: field) != nil, readOnly, type)
          XCTAssertEqual(attribute("required", on: field) != nil, required, type)
          if type == "checkbox" { XCTAssertNotNil(attribute("checked", on: field)) }
        }
      }
    }
  }

  func testDisabledMenuLinksHaveNoDestinationOrHoverState() throws {
    let menu = MenuButtonView(buttonLabel: "Actions", menuItems: [
      .init(value: "open", label: "Open", url: "/open"),
      .init(value: "edit", label: "Edit", url: "/edit", disabled: true),
      .init(value: "delete", label: "Delete", url: "/delete", disabled: true, destructive: true),
    ])
    var items: [DOM.Element] = []
    let styles = HTMLGlobalStyle.collecting {
      items = elements(menu.build()).filter { attribute("role", on: $0) == "menuitem" }
    }
    XCTAssertEqual(items.count, 3)
    let open = try XCTUnwrap(items.first { attribute("data-value", on: $0) == "open" })
    XCTAssertEqual(attribute("href", on: open), "/open")
    XCTAssertEqual(attribute("tabindex", on: open), "0")
    for value in ["edit", "delete"] {
      let disabled = try XCTUnwrap(items.first { attribute("data-value", on: $0) == value })
      XCTAssertNil(attribute("href", on: disabled))
      XCTAssertEqual(attribute("tabindex", on: disabled), "-1")
      XCTAssertEqual(attribute("aria-disabled", on: disabled), "true")
      XCTAssertEqual(attribute("data-disabled", on: disabled), "true")
    }
    let css = styles.currentStyleSheets().map(\.css).joined(separator: "\n")
    XCTAssertTrue(css.contains(".menu-item:hover:not([data-disabled='true'])"))
    XCTAssertTrue(css.contains(".menu-item[data-destructive='true']:hover:not([data-disabled='true'])"))
  }

  func testMenuButtonTriggerUsesNativeButtonWithMenuAriaAndNoAriaPressed() throws {
    let menu = MenuButtonView(
      buttonLabel: "Actions",
      menuItems: [
        .init(value: "open", label: "Open"),
        .init(value: "delete", label: "Delete", destructive: true),
      ],
      chevron: true
    )
    let all = elements(menu.build())
    XCTAssertFalse(
      all.contains { (attribute("class", on: $0) ?? "").contains("toggle-button-view") },
      "MenuButtonView trigger must use ButtonView, not ToggleButtonView"
    )
    let trigger = try XCTUnwrap(
      all.first { $0.tag == "button" && (attribute("class", on: $0) ?? "").contains("menu-button-trigger") }
    )
    let popup = try XCTUnwrap(all.first { attribute("role", on: $0) == "menu" })
    let menuID = try XCTUnwrap(attribute("id", on: popup))
    XCTAssertFalse(menuID.isEmpty)
    XCTAssertEqual(attribute("aria-haspopup", on: trigger), "menu")
    XCTAssertEqual(attribute("aria-expanded", on: trigger), "false")
    XCTAssertEqual(attribute("aria-controls", on: trigger), menuID)
    XCTAssertNil(attribute("aria-pressed", on: trigger))
    XCTAssertTrue(
      elements(trigger).contains { (attribute("class", on: $0) ?? "").contains("animated-up-down-chevron-view") }
    )
  }

  func testClosedAccordionShowsOnlyPersistentActions() throws {
    for persistent in [false, true] {
      let accordion = AccordionView(
        id: "details", actionIcon: "+", actionAlwaysVisible: persistent, actionButtonLabel: "Add",
        title: { "Details" }, content: { "Content" })
      let action = try XCTUnwrap(elements(accordion.build()).first {
        attribute("class", on: $0) == "accordion-action-button"
      })
      XCTAssertEqual(attribute("data-always-visible", on: action), String(persistent))
      XCTAssertEqual(attribute("data-visible", on: action), String(persistent))
    }
  }
}
