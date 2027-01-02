import DOMBuilder
import Foundation
import HTMLBuilder
import XCTest
@testable import WebComponents

/// Verifies `TextInputView`, `TextAreaView`, and `FieldValidationARIA` emit
/// `aria-invalid="true"` only on error, preserve and merge `aria-describedby`
/// tokens cleanly without clobbering or duplicating, and extract form-control
/// IDs from `<id>-validation-message` IDs.
final class ValidationAssociationTests: XCTestCase {
  private func attribute(_ name: String, in element: DOM.Element) -> String? {
    element.attributes.first { $0.0 == name }?.1
  }

  private func hasClass(_ className: String, in element: DOM.Element) -> Bool {
    guard let classes = attribute("class", in: element) else { return false }
    return classes.split(whereSeparator: \.isWhitespace).contains(Substring(className))
  }

  private func descendants(of node: DOM.Node) -> [DOM.Element] {
    var found: [DOM.Element] = []
    if let element = node as? DOM.Element {
      found.append(element)
      for child in element.children {
        found.append(contentsOf: descendants(of: child))
      }
    } else if let fragment = node as? DOM.DocumentFragment {
      for child in fragment.children {
        found.append(contentsOf: descendants(of: child))
      }
    }
    return found
  }

  // MARK: - TextInputView

  func testTextInputViewEmitsAriaInvalidOnlyOnErrorAndRespectsExplicitOverride() throws {
    let defaultRoot = TextInputView(id: "clean-input", name: "clean").build()
    let defaultInput = try XCTUnwrap(descendants(of: defaultRoot).first { $0.tag == "input" })
    XCTAssertNil(attribute("aria-invalid", in: defaultInput))
    XCTAssertNil(attribute("aria-describedby", in: defaultInput))

    let errorRoot = TextInputView(id: "bad-input", name: "bad", status: .error).build()
    let errorWrapper = try XCTUnwrap(errorRoot as? DOM.Element)
    XCTAssertEqual(attribute("data-status", in: errorWrapper), "error")
    XCTAssertTrue(hasClass("text-input-error", in: errorWrapper))
    let errorInput = try XCTUnwrap(descendants(of: errorRoot).first { $0.tag == "input" })
    XCTAssertEqual(attribute("aria-invalid", in: errorInput), "true")
    XCTAssertNil(attribute("aria-describedby", in: errorInput))

    let overrideRoot = TextInputView(
      id: "override-input",
      name: "override",
      status: .error,
      inputAttributes: [("aria-invalid", "grammar")]
    ).build()
    let overrideInput = try XCTUnwrap(descendants(of: overrideRoot).first { $0.tag == "input" })
    XCTAssertEqual(attribute("aria-invalid", in: overrideInput), "grammar")
  }

  func testTextInputViewMergesAriaDescribedbyWithInputAttributesWithoutClobbering() throws {
    let directOnly = TextInputView(
      id: "direct-input",
      name: "direct",
      status: .error,
      ariaDescribedby: "direct-input-validation-message"
    ).build()
    let directEl = try XCTUnwrap(descendants(of: directOnly).first { $0.tag == "input" })
    XCTAssertEqual(attribute("aria-invalid", in: directEl), "true")
    XCTAssertEqual(attribute("aria-describedby", in: directEl), "direct-input-validation-message")

    let attrOnly = TextInputView(
      id: "help-input",
      name: "help",
      inputAttributes: [("aria-describedby", "help-input-help-text")]
    ).build()
    let attrOnlyEl = try XCTUnwrap(descendants(of: attrOnly).first { $0.tag == "input" })
    XCTAssertNil(attribute("aria-invalid", in: attrOnlyEl))
    XCTAssertEqual(attribute("aria-describedby", in: attrOnlyEl), "help-input-help-text")

    let merged = TextInputView(
      id: "merged-input",
      name: "merged",
      status: .error,
      inputAttributes: [
        ("aria-describedby", "merged-input-help-text merged-input-hint"),
        ("data-custom", "yes"),
      ],
      ariaDescribedby: "merged-input-hint merged-input-validation-message"
    ).build()
    let mergedEl = try XCTUnwrap(descendants(of: merged).first { $0.tag == "input" })
    XCTAssertEqual(attribute("aria-invalid", in: mergedEl), "true")
    XCTAssertEqual(
      attribute("aria-describedby", in: mergedEl),
      "merged-input-help-text merged-input-hint merged-input-validation-message")
    XCTAssertEqual(attribute("data-custom", in: mergedEl), "yes")

    let blank = TextInputView(
      id: "blank-described",
      name: "blank",
      ariaDescribedby: "   \t  "
    ).build()
    let blankEl = try XCTUnwrap(descendants(of: blank).first { $0.tag == "input" })
    XCTAssertNil(attribute("aria-describedby", in: blankEl))
  }

  // MARK: - TextAreaView

  func testTextAreaViewEmitsAriaInvalidOnlyOnErrorAndNormalizesAriaDescribedby() throws {
    let defaultRoot = TextAreaView(id: "clean-area", name: "clean").build()
    let defaultArea = try XCTUnwrap(descendants(of: defaultRoot).first { $0.tag == "textarea" })
    XCTAssertNil(attribute("aria-invalid", in: defaultArea))
    XCTAssertNil(attribute("aria-describedby", in: defaultArea))

    let errorRoot = TextAreaView(
      id: "prompt-area",
      name: "prompt",
      status: .error,
      ariaDescribedby: "prompt-area-description  prompt-area-validation-message prompt-area-description"
    ).build()
    let errorWrapper = try XCTUnwrap(errorRoot as? DOM.Element)
    XCTAssertEqual(attribute("data-status", in: errorWrapper), "error")
    XCTAssertTrue(hasClass("text-area-error", in: errorWrapper))
    let errorArea = try XCTUnwrap(descendants(of: errorRoot).first { $0.tag == "textarea" })
    XCTAssertEqual(attribute("aria-invalid", in: errorArea), "true")
    XCTAssertEqual(
      attribute("aria-describedby", in: errorArea),
      "prompt-area-description prompt-area-validation-message")

    let blankRoot = TextAreaView(
      id: "blank-area",
      name: "blank",
      ariaDescribedby: "   "
    ).build()
    let blankArea = try XCTUnwrap(descendants(of: blankRoot).first { $0.tag == "textarea" })
    XCTAssertNil(attribute("aria-invalid", in: blankArea))
    XCTAssertNil(attribute("aria-describedby", in: blankArea))
  }

  // MARK: - FieldValidationARIA pure helpers

  func testFieldValidationARIAHelpersMergeTokensAndResolveControlIDs() {
    XCTAssertNil(FieldValidationARIA.mergedDescribedBy([]))
    XCTAssertNil(FieldValidationARIA.mergedDescribedBy([nil, "", " \t\n "]))
    XCTAssertEqual(
      FieldValidationARIA.mergedDescribedBy(["desc-id\thint-id", "hint-id  err-id", nil]),
      "desc-id hint-id err-id")

    XCTAssertEqual(
      FieldValidationARIA.controlID(forValidationMessageID: "avatar-file-validation-message"),
      "avatar-file")
    XCTAssertEqual(
      FieldValidationARIA.controlID(forValidationMessageID: "edit-profile-password-validation-message"),
      "edit-profile-password")
    XCTAssertNil(FieldValidationARIA.controlID(forValidationMessageID: "-validation-message"))
    XCTAssertNil(FieldValidationARIA.controlID(forValidationMessageID: "avatar-file-help-text"))
    XCTAssertNil(FieldValidationARIA.controlID(forValidationMessageID: ""))

    XCTAssertTrue(FieldValidationARIA.isFormControlTag("INPUT"))
    XCTAssertTrue(FieldValidationARIA.isFormControlTag("input"))
    XCTAssertTrue(FieldValidationARIA.isFormControlTag("TEXTAREA"))
    XCTAssertTrue(FieldValidationARIA.isFormControlTag("textarea"))
    XCTAssertTrue(FieldValidationARIA.isFormControlTag("SELECT"))
    XCTAssertTrue(FieldValidationARIA.isFormControlTag("Select"))
    XCTAssertFalse(FieldValidationARIA.isFormControlTag("DIV"))
    XCTAssertFalse(FieldValidationARIA.isFormControlTag("SPAN"))
    XCTAssertFalse(FieldValidationARIA.isFormControlTag(""))

    // Explicit empty `form=""` has no form owner; absent `form` inherits enclosing form.
    XCTAssertEqual(FieldValidationARIA.formOwnerTarget(formAttribute: nil), .enclosing)
    XCTAssertEqual(FieldValidationARIA.formOwnerTarget(formAttribute: ""), .none)
    XCTAssertEqual(FieldValidationARIA.formOwnerTarget(formAttribute: "form-b"), .elementID("form-b"))

    // Native required selects are included in the constrained control selector.
    XCTAssertTrue(FieldValidationARIA.controlSelector.contains("select[required]"))
  }

  func testFieldValidationClientFiltersByResolvedOwnerAndValidatesNativeRequiredSelects() throws {
    let url = URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent()
      .deletingLastPathComponent()
      .deletingLastPathComponent()
      .appendingPathComponent("Sources/WebComponents/FieldValidationMessageView.swift")
    let source = try String(contentsOf: url, encoding: .utf8)

    XCTAssertTrue(source.contains("FieldValidationARIA.formOwnerTarget(formAttribute: element.getAttribute(\"form\"))"))
    XCTAssertTrue(source.contains("for control in candidates where owner(of: control)?.id == form.id"))
    XCTAssertTrue(source.contains("else if let select = control as? HTML.HTMLSelectElement"))
    XCTAssertTrue(source.contains("HTML.HTMLInputElement(id: select.id).validity"))
    XCTAssertTrue(source.contains("document.addEventListener(.change, revalidateFromEvent)"))
  }
}
