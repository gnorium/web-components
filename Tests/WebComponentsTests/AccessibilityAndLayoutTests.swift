import CSSBuilder
import DOMBuilder
import DesignTokens
import HTMLBuilder
import WebTypes
import XCTest
@testable import WebComponents

final class AccessibilityAndLayoutTests: XCTestCase {
  private func capture(_ build: () -> DOM.Node) throws -> (DOM.Element, String) {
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

  private func descendants(of element: DOM.Element) -> [DOM.Element] {
    var found: [DOM.Element] = [element]
    for child in element.children {
      if let childElement = child as? DOM.Element {
        found.append(contentsOf: descendants(of: childElement))
      }
    }
    return found
  }

  // MARK: - P1-04: TypeaheadSearchState stale selection & out-of-order rejection

  func testTypeaheadClearsSelectionSynchronouslyOnInputAndRejectsStaleEnter() {
    var state = TypeaheadSearchState()
    XCTAssertTrue(state.acceptMenuUpdate(originatingQuery: "ham", liveQuery: "ham", itemCount: 3))
    XCTAssertTrue(state.moveSelection(delta: 1, itemCount: 3, liveQuery: "ham"))
    XCTAssertEqual(state.selectedIndex, 0)
    XCTAssertEqual(state.selectedIndexForSubmit(liveQuery: "ham", itemCount: 3), 0)

    // Editing the query synchronously clears selection and invalidates old results.
    state.onInput("hamlet")
    XCTAssertEqual(state.selectedIndex, -1)
    XCTAssertFalse(state.matchesResults("hamlet"))
    XCTAssertNil(state.selectedIndexForSubmit(liveQuery: "hamlet", itemCount: 3))

    // Arrow navigation during the debounce cannot highlight stale results.
    XCTAssertFalse(state.moveSelection(delta: 1, itemCount: 3, liveQuery: "hamlet"))
    XCTAssertEqual(state.selectedIndex, -1)

    // Out-of-order late response for "ham" is rejected while input displays "hamlet".
    XCTAssertFalse(state.acceptMenuUpdate(originatingQuery: "ham", liveQuery: "hamlet", itemCount: 3))
    XCTAssertFalse(state.matchesResults("hamlet"))

    // Matching response for "hamlet" is accepted and navigable.
    XCTAssertTrue(state.acceptMenuUpdate(originatingQuery: "hamlet", liveQuery: "hamlet", itemCount: 2))
    XCTAssertTrue(state.moveSelection(delta: 1, itemCount: 2, liveQuery: "hamlet"))
    XCTAssertEqual(state.selectedIndexForSubmit(liveQuery: "hamlet", itemCount: 2), 0)
  }

  // MARK: - P1-06: DropdownView listbox/option/multiselectable ARIA

  func testOrdinarySingleSelectDropdownEmitsFullListboxSemantics() throws {
    let options = [
      DropdownView.DropdownOption(value: "eng", display: "English"),
      DropdownView.DropdownOption(value: "fra", display: "French"),
    ]
    let (root, _) = try capture {
      DropdownView(
        id: "lang",
        name: "language",
        label: "Language",
        options: options,
        selectedValue: "fra"
      ).build()
    }
    let all = descendants(of: root)

    let trigger = try XCTUnwrap(all.first { attribute("id", in: $0) == "lang-trigger" })
    XCTAssertEqual(attribute("aria-haspopup", in: trigger), "listbox")
    XCTAssertEqual(attribute("aria-expanded", in: trigger), "false")
    XCTAssertEqual(attribute("aria-controls", in: trigger), "lang-options")
    XCTAssertEqual(attribute("aria-labelledby", in: trigger), "lang-label lang-value")

    let searchInput = try XCTUnwrap(all.first { hasClass("search-input", in: $0) })
    XCTAssertEqual(attribute("role", in: searchInput), "combobox")
    XCTAssertEqual(attribute("aria-autocomplete", in: searchInput), "list")
    XCTAssertEqual(attribute("aria-expanded", in: searchInput), "false")
    XCTAssertEqual(attribute("aria-controls", in: searchInput), "lang-options")

    let listbox = try XCTUnwrap(all.first { hasClass("dropdown-options-list", in: $0) })
    XCTAssertEqual(attribute("id", in: listbox), "lang-options")
    XCTAssertEqual(attribute("role", in: listbox), "listbox")
    XCTAssertEqual(attribute("aria-labelledby", in: listbox), "lang-label")
    XCTAssertNil(attribute("aria-multiselectable", in: listbox))

    let renderedOptions = all.filter { hasClass("dropdown-option", in: $0) }
    XCTAssertEqual(renderedOptions.count, 2)
    XCTAssertEqual(attribute("id", in: renderedOptions[0]), "lang-option-0")
    XCTAssertEqual(attribute("role", in: renderedOptions[0]), "option")
    XCTAssertEqual(attribute("aria-selected", in: renderedOptions[0]), "false")
    XCTAssertEqual(attribute("id", in: renderedOptions[1]), "lang-option-1")
    XCTAssertEqual(attribute("role", in: renderedOptions[1]), "option")
    XCTAssertEqual(attribute("aria-selected", in: renderedOptions[1]), "true")
  }

  func testMultiSelectDropdownEmitsAriaMultiselectable() throws {
    let options = [
      DropdownView.DropdownOption(value: "a", display: "Alpha"),
      DropdownView.DropdownOption(value: "b", display: "Beta"),
    ]
    let (root, _) = try capture {
      DropdownView(
        id: "rel",
        name: "relations",
        label: "Relations",
        options: options,
        multiple: true,
        selectedValues: ["a", "b"]
      ).build()
    }
    let all = descendants(of: root)
    let listbox = try XCTUnwrap(all.first { hasClass("dropdown-options-list", in: $0) })
    XCTAssertEqual(attribute("role", in: listbox), "listbox")
    XCTAssertEqual(attribute("aria-multiselectable", in: listbox), "true")
    let renderedOptions = all.filter { hasClass("dropdown-option", in: $0) }
    XCTAssertEqual(renderedOptions.map { attribute("aria-selected", in: $0) }, ["true", "true"])
  }

  func testDisabledDropdownOmitsDanglingAriaControls() throws {
    let options = [DropdownView.DropdownOption(value: "a", display: "Alpha")]
    let (root, _) = try capture {
      DropdownView(id: "locked", name: "locked", label: "Locked", options: options, disabled: true).build()
    }
    let all = descendants(of: root)
    let trigger = try XCTUnwrap(all.first { attribute("id", in: $0) == "locked-trigger" })
    XCTAssertNil(attribute("aria-controls", in: trigger))
    XCTAssertNil(all.first { hasClass("dropdown-options-list", in: $0) })
  }

  // MARK: - P1-08: SearchMenuView dialog semantics

  func testSearchMenuOverlayDeclaresModalDialogSemantics() throws {
    let (root, _) = try capture {
      SearchMenuView().build()
    }
    XCTAssertEqual(attribute("role", in: root), "dialog")
    XCTAssertEqual(attribute("aria-modal", in: root), "true")
    XCTAssertEqual(attribute("aria-label", in: root), "Search")
    XCTAssertEqual(attribute("aria-hidden", in: root), "true")
    XCTAssertEqual(attribute("inert", in: root), "")

    let backdrop = try XCTUnwrap(descendants(of: root).first { hasClass("search-menu-backdrop", in: $0) })
    XCTAssertEqual(attribute("aria-hidden", in: backdrop), "true")
  }

  // MARK: - P1-10: DialogView narrow-phone action stacking

  func testDialogFooterActionsWrapAndStackOnNarrowContainers() throws {
    let (root, css) = try capture {
      DialogView(
        title: "Discard changes",
        primaryAction: .init(label: "Reassign and Discard", color: .red),
        defaultAction: .cancel
      ) {
        p { "Reassign records before discarding." }
      }.build()
    }
    let actions = try XCTUnwrap(descendants(of: root).first { hasClass("dialog-footer-actions", in: $0) })
    XCTAssertEqual(attribute("data-stacked", in: actions), "false")
    XCTAssertEqual(attribute("data-wrap-stacked", in: actions), "false")

    XCTAssertTrue(css.contains("container-type: inline-size"), css)
    XCTAssertTrue(css.contains("flex-wrap: wrap"), css)
    XCTAssertTrue(css.contains("@container (max-width: 420px)"), css)
    XCTAssertTrue(css.contains(".dialog-footer-actions[data-wrap-stacked='true']"), css)
  }

  // MARK: - P2-01: Native ARIA label association on LabelView / FieldView / MenuView / SelectView

  func testFieldAndSelectWireNonLabelableAriaAttributesCleanly() throws {
    let items = [
      MenuItemView.MenuItemData(value: "envoy", label: "Envoy"),
      MenuItemView.MenuItemData(value: "juror", label: "Juror"),
    ]
    let (root, _) = try capture {
      FieldView(
        id: "field-role",
        labelID: "field-role-label",
        isLabelable: false
      ) {
        "Role"
      } input: {
        SelectView(
          id: "field-role",
          name: "role",
          menuItems: items,
          selectedValue: "envoy",
          ariaLabelledby: "field-role-label",
          ariaDescribedby: "field-role-help-text",
          ariaRequired: true
        )
      } helpText: {
        "Select member standing."
      }.build()
    }
    let all = descendants(of: root)

    // No invalid <label for="field-role"> pointing at a non-labelable <div role="combobox">.
    XCTAssertNil(all.first { $0.tag == "label" && attribute("for", in: $0) == "field-role" })

    let labelSpan = try XCTUnwrap(all.first { attribute("id", in: $0) == "field-role-label" })
    XCTAssertEqual(labelSpan.tag, "span")
    XCTAssertTrue(hasClass("label-control", in: labelSpan))

    let helpText = try XCTUnwrap(all.first { attribute("id", in: $0) == "field-role-help-text" })
    XCTAssertTrue(hasClass("field-help-text", in: helpText))

    let handle = try XCTUnwrap(all.first { hasClass("select-handle", in: $0) })
    XCTAssertEqual(attribute("role", in: handle), "combobox")
    XCTAssertEqual(attribute("aria-labelledby", in: handle), "field-role-label")
    XCTAssertEqual(attribute("aria-describedby", in: handle), "field-role-help-text")
    XCTAssertEqual(attribute("aria-controls", in: handle), "field-role-listbox")
    XCTAssertEqual(attribute("aria-required", in: handle), "true")

    let listbox = try XCTUnwrap(all.first { hasClass("menu-list", in: $0) })
    XCTAssertEqual(listbox.tag, "ul")
    XCTAssertEqual(attribute("id", in: listbox), "field-role-listbox")
    XCTAssertEqual(attribute("role", in: listbox), "listbox")
    XCTAssertEqual(attribute("aria-labelledby", in: listbox), "field-role-label")
  }

  func testDefaultFieldViewPreservesNativeLabelFor() throws {
    let (root, _) = try capture {
      FieldView(id: "field-email") {
        "Email"
      } input: {
        TextInputView(id: "field-email", name: "email")
      }.build()
    }
    let nativeLabel = try XCTUnwrap(descendants(of: root).first { $0.tag == "label" })
    XCTAssertEqual(attribute("for", in: nativeLabel), "field-email")
  }

  // MARK: - P2-05: TextInputView & TextAreaView RTL icon positioning

  func testTextInputAndTextAreaIconsUseLogicalInlineOffsets() throws {
    let (_, inputCSS) = try capture {
      TextInputView(
        id: "t",
        name: "t",
        clearable: true,
        startIcon: "S",
        endIcon: "E"
      ).build()
    }
    let startIconRule = try XCTUnwrap(
      inputCSS.components(separatedBy: "}").first {
        $0.contains(".text-input-start-icon") && !$0.contains(".text-input-end-icon") && !$0.contains("grid-row")
      }
    )
    XCTAssertTrue(startIconRule.contains("inset-inline-start:"), startIconRule)
    XCTAssertFalse(startIconRule.contains("left:"), startIconRule)

    let endIconRule = try XCTUnwrap(
      inputCSS.components(separatedBy: "}").first {
        $0.contains(".text-input-end-icon") && !$0.contains(".text-input-start-icon") && !$0.contains("grid-row")
      }
    )
    XCTAssertTrue(endIconRule.contains("inset-inline-end:"), endIconRule)
    XCTAssertFalse(endIconRule.contains("right:"), endIconRule)

    let clearBtnRule = try XCTUnwrap(
      inputCSS.components(separatedBy: "}").first {
        $0.contains(".text-input-clear-button") && $0.contains("position: absolute")
      }
    )
    XCTAssertTrue(clearBtnRule.contains("inset-inline-end:"), clearBtnRule)
    XCTAssertFalse(clearBtnRule.contains("right:"), clearBtnRule)

    let (_, areaCSS) = try capture {
      TextAreaView(id: "a", name: "a", startIcon: "S", endIcon: "E").build()
    }
    let areaStartRule = try XCTUnwrap(
      areaCSS.components(separatedBy: "}").first {
        $0.contains(".text-area-start-icon") && !$0.contains(".text-area-end-icon") && !$0.contains("phone-step")
      }
    )
    XCTAssertTrue(areaStartRule.contains("inset-inline-start:"), areaStartRule)
    XCTAssertFalse(areaStartRule.contains("left:"), areaStartRule)

    let areaEndRule = try XCTUnwrap(
      areaCSS.components(separatedBy: "}").first {
        $0.contains(".text-area-end-icon") && !$0.contains(".text-area-start-icon") && !$0.contains("phone-step")
      }
    )
    XCTAssertTrue(areaEndRule.contains("inset-inline-end:"), areaEndRule)
    XCTAssertFalse(areaEndRule.contains("right:"), areaEndRule)
  }

  // MARK: - P2-09: SearchInputView z-index token

  func testSearchInputUsesStackingZIndexToken() throws {
    let (_, css) = try capture {
      SearchInputView(searchIcon: true, endControl: [span { "x" }.build()]).build()
    }
    XCTAssertTrue(css.contains("z-index: var(--z-index-stacking-1)"), css)
    XCTAssertFalse(css.contains("z-index: 1;"), css)
  }

  // MARK: - P2-11: ToggleSwitchView clickable track, disabled checked thumb, RTL

  func testToggleSwitchTrackIsClickableLabelAndGripUsesLogicalCheckedPosition() throws {
    let (root, css) = try capture {
      ToggleSwitchView(id: "notifications", name: "notifications", checked: true, disabled: true) {
        "Enable notifications"
      }.build()
    }
    let all = descendants(of: root)

    let input = try XCTUnwrap(all.first { hasClass("toggle-switch-input", in: $0) })
    XCTAssertEqual(attribute("role", in: input), "switch")

    let track = try XCTUnwrap(all.first { hasClass("toggle-switch-switch", in: $0) })
    XCTAssertEqual(track.tag, "span")
    XCTAssertNil(attribute("for", in: track))
    XCTAssertEqual(attribute("aria-hidden", in: track), "true")

    let gripRule = try XCTUnwrap(
      css.components(separatedBy: "}").first {
        $0.contains(".toggle-switch-grip") && $0.contains("--spacing-toggle-switch-grip-start")
      }
    )
    XCTAssertTrue(gripRule.contains("inset-inline-start: var(--spacing-toggle-switch-grip-start)"), gripRule)
    XCTAssertFalse(gripRule.contains("left:"), gripRule)

    let checkedGripRule = try XCTUnwrap(
      css.components(separatedBy: "}").first {
        $0.contains(".toggle-switch-grip") && $0.contains("--spacing-toggle-switch-grip-end")
      }
    )
    XCTAssertTrue(checkedGripRule.contains(":checked"), checkedGripRule)
    XCTAssertTrue(checkedGripRule.contains("+ .toggle-switch-switch .toggle-switch-grip"), checkedGripRule)
    XCTAssertFalse(checkedGripRule.contains(":not(:disabled)"), checkedGripRule)
    XCTAssertTrue(checkedGripRule.contains("inset-inline-start: var(--spacing-toggle-switch-grip-end)"), checkedGripRule)
    XCTAssertFalse(checkedGripRule.contains("left:"), checkedGripRule)
  }
}
