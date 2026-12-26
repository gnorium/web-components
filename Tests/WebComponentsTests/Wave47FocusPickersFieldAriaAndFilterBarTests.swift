import CSSBuilder
import DOMBuilder
import DesignTokens
import Foundation
import HTMLBuilder
import WebTypes
import XCTest
@testable import WebComponents

/// Wave 47 (`WP-47E`, Findings `F06`, `F07`, `F08`, `F25`, `F26`, `F27`):
/// Verifies read-only and error `:focus-visible` styling on `TextInputView` and
/// `TextAreaView`, `colorOnSolid` selected-option focus on `TimeInputPartView`,
/// `ScrollPort.revealManagedSurface` geometry and picker wiring, ARIA-valid
/// `role="combobox"` dialog-picker triggers, `FieldView` `aria-describedby`
/// merging and preservation, and `FilterBarAria` group/value/remove labeling.
final class Wave47FocusPickersFieldAriaAndFilterBarTests: XCTestCase {
  private func captureSheets(_ build: () -> DOM.Node) throws -> (DOM.Element, [(owner: String, css: String)]) {
    var node: DOM.Node?
    let sheets = HTMLGlobalStyle.collecting { node = build() }.currentStyleSheets()
    return (try XCTUnwrap(node as? DOM.Element), sheets)
  }

  private func capture(_ build: () -> DOM.Node) throws -> (DOM.Element, String) {
    let (element, sheets) = try captureSheets(build)
    return (element, sheets.map(\.css).joined(separator: "\n"))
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

  private func sourceText(for fileName: String) throws -> String {
    let packageRoot = URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent()
      .deletingLastPathComponent()
      .deletingLastPathComponent()
    let fileURL = packageRoot
      .appendingPathComponent("Sources")
      .appendingPathComponent("WebComponents")
      .appendingPathComponent(fileName)
    return try String(contentsOf: fileURL, encoding: .utf8)
  }

  // MARK: - F06: Read-Only & Error :focus-visible on TextInputView & TextAreaView

  func testTextInputViewRestoresFocusVisibleForReadOnlyAndErrorInputs() throws {
    let (_, rawCSS) = try capture {
      TextInputView(id: "pk", name: "pk", value: "42", readonly: true).build()
    }
    let css = compactCSS(rawCSS)

    // Enabled non-error inputs (including read-only) receive `:focus-visible`
    // without a `:not(.text-input-read-only)` exclusion.
    XCTAssertTrue(
      css.contains(
        ".text-input-view:not(.text-input-disabled):not(:has(.text-input-input:disabled)):not(.text-input-error) .text-input-input:focus-visible{"
      ),
      rawCSS
    )
    XCTAssertFalse(
      css.contains(":not(.text-input-read-only) .text-input-input:focus-visible"),
      rawCSS
    )

    // Error inputs preserve red border while drawing an offset thick blue focus ring.
    let errorFocusSelector =
      ".text-input-view.text-input-error:not(.text-input-disabled):not(:has(.text-input-input:disabled)) .text-input-input:focus-visible{"
    let errorRange = try XCTUnwrap(css.range(of: errorFocusSelector), rawCSS)
    let errorTail = css[errorRange.upperBound...]
    let errorEnd = try XCTUnwrap(errorTail.firstIndex(of: "}"))
    let errorDecl = String(errorTail[..<errorEnd])
    XCTAssertTrue(errorDecl.contains("border-color:var(--border-color-red) !important"), errorDecl)
    XCTAssertTrue(
      errorDecl.contains("outline:var(--border-width-thick) solid var(--border-color-blue-focus) !important"),
      errorDecl
    )
    XCTAssertTrue(errorDecl.contains("outline-offset:2px !important"), errorDecl)
    XCTAssertFalse(css.contains("box-shadow"), rawCSS)
  }

  func testTextAreaViewRestoresFocusVisibleForReadOnlyAndErrorTextAreas() throws {
    let (_, rawCSS) = try capture {
      TextAreaView(id: "notes", name: "notes", value: "Read only", readonly: true).build()
    }
    let css = compactCSS(rawCSS)

    // Enabled non-error textareas (including read-only) receive `:focus-visible`
    // without a `:not(.text-area-read-only)` exclusion.
    XCTAssertTrue(
      css.contains(
        ".text-area-view:not(.text-area-disabled):not(:has(.text-area-input:disabled)):not(.text-area-error) .text-area-input:focus-visible{"
      ),
      rawCSS
    )
    XCTAssertFalse(
      css.contains(":not(.text-area-read-only) .text-area-input:focus-visible"),
      rawCSS
    )

    // Error textareas preserve red border while drawing an offset thick blue focus ring.
    let errorFocusSelector =
      ".text-area-view.text-area-error:not(.text-area-disabled):not(:has(.text-area-input:disabled)) .text-area-input:focus-visible{"
    let errorRange = try XCTUnwrap(css.range(of: errorFocusSelector), rawCSS)
    let errorTail = css[errorRange.upperBound...]
    let errorEnd = try XCTUnwrap(errorTail.firstIndex(of: "}"))
    let errorDecl = String(errorTail[..<errorEnd])
    XCTAssertTrue(errorDecl.contains("border-color:var(--border-color-red) !important"), errorDecl)
    XCTAssertTrue(
      errorDecl.contains("outline:var(--border-width-thick) solid var(--border-color-blue-focus) !important"),
      errorDecl
    )
    XCTAssertTrue(errorDecl.contains("outline-offset:2px !important"), errorDecl)
    XCTAssertFalse(css.contains("box-shadow"), rawCSS)
  }

  // MARK: - F07: Selected Time Option Focus Uses colorOnSolid

  func testTimeInputPartViewUsesColorOnSolidInsetFocusForSelectedOption() throws {
    let (_, rawCSS) = try capture {
      TimeInputPartView(part: "start", caption: "Time start", tooltip: nil, time: TimeOfDay(hour12: 9, minute: 30, pm: false)).build()
    }
    let css = compactCSS(rawCSS)

    // Unselected options retain blue focus outline.
    XCTAssertTrue(
      css.contains(
        ".time-input-part-view .time-input-option:focus-visible{outline:var(--border-width-thick) solid var(--border-color-blue-focus);"
      ),
      rawCSS
    )

    // Selected solid-blue options use contrasting `var(--color-on-solid)` inset focus ring.
    let selectedFocus = ".time-input-part-view .time-input-option[aria-selected='true']:focus-visible{"
    let start = try XCTUnwrap(css.range(of: selectedFocus), rawCSS)
    let tail = css[start.upperBound...]
    let end = try XCTUnwrap(tail.firstIndex(of: "}"))
    let decl = String(tail[..<end])
    XCTAssertTrue(decl.contains("outline:var(--border-width-thick) solid var(--color-on-solid)"), decl)
    XCTAssertTrue(decl.contains("outline-offset:calc(-2 * var(--border-width-thick))"), decl)
  }

  // MARK: - F08: ScrollPort.revealManagedSurface Geometry & Picker Wiring

  func testScrollPortConstrainedMaxHeightPreservesFittingSurfacesAndCapsOverflowingPhoneSurfaces() {
    // Desktop / tall viewport where the surface already fits: returns nil so CSS height stands.
    XCTAssertNil(
      ScrollPort.constrainedScrollableMaxHeight(
        surfaceHeight: 360,
        scrollableHeight: 300,
        viewportHeight: 900,
        margin: 8
      )
    )

    // 320x568 phone with stacked date-range popover (~660px tall, 50px footer, 610px body):
    // available = 568 - 16 = 552, chrome = 50 -> max-height = 502px.
    XCTAssertEqual(
      ScrollPort.constrainedScrollableMaxHeight(
        surfaceHeight: 660,
        scrollableHeight: 610,
        viewportHeight: 568,
        margin: 8
      ),
      502
    )

    // Very short viewport respects the minimumHeight floor (80px).
    XCTAssertEqual(
      ScrollPort.constrainedScrollableMaxHeight(
        surfaceHeight: 400,
        scrollableHeight: 200,
        viewportHeight: 240,
        margin: 8,
        minimumHeight: 80
      ),
      80
    )

    // Never expands a scroller whose natural height is already smaller than the target cap.
    XCTAssertNil(
      ScrollPort.constrainedScrollableMaxHeight(
        surfaceHeight: 600,
        scrollableHeight: 70,
        viewportHeight: 568,
        margin: 8,
        minimumHeight: 80
      )
    )
  }

  func testScrollPortMinimalRevealDeltaScrollsMinimallyForFittingAndTallSurfaces() {
    // Already completely onscreen inside [8, 560].
    XCTAssertEqual(
      ScrollPort.minimalRevealDelta(
        surfaceTop: 100, surfaceBottom: 420,
        focusTop: 200, focusBottom: 240,
        viewTop: 8, viewBottom: 560
      ),
      0
    )

    // Opens below phone viewport bottom: scrolls down by exact bottom overhang (820 - 560 = 260).
    XCTAssertEqual(
      ScrollPort.minimalRevealDelta(
        surfaceTop: 504, surfaceBottom: 820,
        focusTop: 760, focusBottom: 800,
        viewTop: 8, viewBottom: 560
      ),
      260
    )

    // Extends above viewport top: scrolls up minimally (-28).
    XCTAssertEqual(
      ScrollPort.minimalRevealDelta(
        surfaceTop: -20, surfaceBottom: 300,
        focusTop: 10, focusBottom: 50,
        viewTop: 8, viewBottom: 560
      ),
      -28
    )

    // Surface taller than viewport: reveals focusTarget cleanly inside [8, 560].
    XCTAssertEqual(
      ScrollPort.minimalRevealDelta(
        surfaceTop: 100, surfaceBottom: 800,
        focusTop: 620, focusBottom: 660,
        viewTop: 8, viewBottom: 560
      ),
      100
    )
    XCTAssertEqual(
      ScrollPort.minimalRevealDelta(
        surfaceTop: -200, surfaceBottom: 600,
        focusTop: -30, focusBottom: 10,
        viewTop: 8, viewBottom: 560
      ),
      -38
    )
  }

  func testManagedPickersAndDropdownWireScrollPortRevealManagedSurfaceAndScrollableBodies() throws {
    let scrollPortSource = try sourceText(for: "ScrollPort.swift")
    XCTAssertTrue(scrollPortSource.contains("public static func revealManagedSurface("))
    XCTAssertTrue(scrollPortSource.contains("surface: DOM.Element"))
    XCTAssertTrue(scrollPortSource.contains("scrollable: DOM.Element?"))
    XCTAssertTrue(scrollPortSource.contains("focusTarget: DOM.Element?"))
    XCTAssertTrue(scrollPortSource.contains("margin: Double = 8.0"))

    let datePickerSource = try sourceText(for: "DatePickerView.swift")
    XCTAssertTrue(datePickerSource.contains("ScrollPort.revealManagedSurface("))
    XCTAssertTrue(datePickerSource.contains("ScrollPort.resetManagedSurface("))
    let (_, dateCSS) = try capture { DatePickerView(id: "dp", name: "dp", range: true).build() }
    XCTAssertTrue(compactCSS(dateCSS).contains(".date-picker-popover .popover-body{padding:var(--spacing-8) !important;overflow-y:auto;"))

    let timeInputSource = try sourceText(for: "TimeInputView.swift")
    XCTAssertTrue(timeInputSource.contains("ScrollPort.revealManagedSurface("))
    XCTAssertTrue(timeInputSource.contains("ScrollPort.resetManagedSurface("))
    let (_, timeCSS) = try capture { TimeInputView(id: "ti", name: "ti", range: true).build() }
    XCTAssertTrue(compactCSS(timeCSS).contains(".time-input-popover .popover-body{padding:var(--spacing-8) !important;overflow-y:auto;"))

    let numberRangeSource = try sourceText(for: "NumberRangeInputView.swift")
    XCTAssertTrue(numberRangeSource.contains("ScrollPort.revealManagedSurface(surface: popover, scrollable: nil, focusTarget: startInput)"))

    let dropdownSource = try sourceText(for: "DropdownView.swift")
    XCTAssertTrue(dropdownSource.contains("private func highlightOption(at index: Int)"))
    XCTAssertTrue(dropdownSource.contains("ScrollPort.revealManagedSurface("))
  }

  // MARK: - F25: ARIA-Valid role="combobox" Dialog-Picker Triggers

  func testDateTimeAndNumberRangePickersEmitValidComboboxDialogTriggerAndHiddenToggles() throws {
    // 1. DatePickerView (unlabeled filter usage + labeled form usage)
    let (dateRoot, _) = try capture {
      DatePickerView(id: "fashioned-on", name: "fashionedOn", placeholder: "Fashioned on", range: true).build()
    }
    let dateAll = descendants(of: dateRoot)
    let dateField = try XCTUnwrap(dateAll.first { attribute("id", in: $0) == "fashioned-on" })
    XCTAssertEqual(dateField.tag, "input")
    XCTAssertEqual(attribute("role", in: dateField), "combobox")
    XCTAssertEqual(attribute("aria-haspopup", in: dateField), "dialog")
    XCTAssertEqual(attribute("aria-expanded", in: dateField), "false")
    XCTAssertEqual(attribute("aria-controls", in: dateField), "fashioned-on-popover")
    XCTAssertEqual(attribute("aria-label", in: dateField), "Fashioned on")

    let dateToggle = try XCTUnwrap(dateAll.first { hasClass("date-picker-toggle", in: $0) })
    XCTAssertEqual(attribute("tabindex", in: dateToggle), "-1")
    XCTAssertEqual(attribute("aria-hidden", in: dateToggle), "true")

    let (labeledDateRoot, _) = try capture {
      DatePickerView(id: "granted-date", name: "grantedDate", placeholder: "Granted date", label: "Granted date").build()
    }
    let labeledDateField = try XCTUnwrap(descendants(of: labeledDateRoot).first { attribute("id", in: $0) == "granted-date" })
    XCTAssertEqual(attribute("role", in: labeledDateField), "combobox")
    XCTAssertNil(attribute("aria-label", in: labeledDateField))

    // 2. TimeInputView (unlabeled filter usage + labeled form usage)
    let (timeRoot, _) = try capture {
      TimeInputView(id: "fashioned-at", name: "fashionedAt", placeholder: "Fashioned at", range: true).build()
    }
    let timeAll = descendants(of: timeRoot)
    let timeField = try XCTUnwrap(timeAll.first { attribute("id", in: $0) == "fashioned-at" })
    XCTAssertEqual(timeField.tag, "input")
    XCTAssertEqual(attribute("role", in: timeField), "combobox")
    XCTAssertEqual(attribute("aria-haspopup", in: timeField), "dialog")
    XCTAssertEqual(attribute("aria-expanded", in: timeField), "false")
    XCTAssertEqual(attribute("aria-controls", in: timeField), "fashioned-at-popover")
    XCTAssertEqual(attribute("aria-label", in: timeField), "Fashioned at")

    let timeToggle = try XCTUnwrap(timeAll.first { hasClass("time-input-toggle", in: $0) })
    XCTAssertEqual(attribute("tabindex", in: timeToggle), "-1")
    XCTAssertEqual(attribute("aria-hidden", in: timeToggle), "true")

    let (labeledTimeRoot, _) = try capture {
      TimeInputView(id: "granted-time", name: "grantedTime", placeholder: "Granted time", label: "Granted time").build()
    }
    let labeledTimeField = try XCTUnwrap(descendants(of: labeledTimeRoot).first { attribute("id", in: $0) == "granted-time" })
    XCTAssertEqual(attribute("role", in: labeledTimeField), "combobox")
    XCTAssertNil(attribute("aria-label", in: labeledTimeField))

    // 3. NumberRangeInputView
    let (rangeRoot, _) = try capture {
      NumberRangeInputView(id: "tokens-range", name: "tokens", label: "Tokens").build()
    }
    let rangeField = try XCTUnwrap(descendants(of: rangeRoot).first { attribute("id", in: $0) == "tokens-range" })
    XCTAssertEqual(rangeField.tag, "input")
    XCTAssertEqual(attribute("role", in: rangeField), "combobox")
    XCTAssertEqual(attribute("aria-haspopup", in: rangeField), "dialog")
    XCTAssertEqual(attribute("aria-expanded", in: rangeField), "false")
    XCTAssertEqual(attribute("aria-controls", in: rangeField), "tokens-range-popover")
    XCTAssertEqual(attribute("aria-label", in: rangeField), "Tokens")
  }

  // MARK: - F26: FieldView aria-describedby Merging & Preservation

  func testFieldViewMergesDescriptionHelpTextAndValidationMessageWithoutClobbering() throws {
    // VerifyMFAView / SetupMFAView structure: description without explicit ariaDescribedby on TextInputView.
    let (mfaRoot, _) = try capture {
      FieldView(id: "verify-mfa-code") {
        "Code"
      } description: {
        "The 6-digit code your authenticator app shows."
      } input: {
        TextInputView(id: "verify-mfa-code", name: "code", placeholder: "Code", required: true)
      }.build()
    }
    let mfaAll = descendants(of: mfaRoot)
    let mfaDesc = try XCTUnwrap(mfaAll.first { attribute("id", in: $0) == "verify-mfa-code-description" })
    XCTAssertTrue(hasClass("label-description", in: mfaDesc))
    let mfaInput = try XCTUnwrap(mfaAll.first { $0.tag == "input" && attribute("id", in: $0) == "verify-mfa-code" })
    XCTAssertEqual(attribute("aria-describedby", in: mfaInput), "verify-mfa-code-description")

    // Full merge: existing custom token + description + helpText + error validation message.
    let (fullRoot, _) = try capture {
      FieldView(
        id: "setup-mfa-code",
        status: .error,
        messages: .init(error: "Enter the 6-digit code.")
      ) {
        "Code"
      } description: {
        "The 6-digit code the app shows."
      } input: {
        TextInputView(
          id: "setup-mfa-code",
          name: "code",
          status: .error,
          ariaDescribedby: "custom-hint setup-mfa-code-description"
        )
      } helpText: {
        "Codes rotate every 30 seconds."
      }.build()
    }
    let fullInput = try XCTUnwrap(
      descendants(of: fullRoot).first { $0.tag == "input" && attribute("id", in: $0) == "setup-mfa-code" }
    )
    XCTAssertEqual(
      attribute("aria-describedby", in: fullInput),
      "custom-hint setup-mfa-code-description setup-mfa-code-help-text setup-mfa-code-validation-message"
    )
    XCTAssertEqual(
      fullInput.attributes.filter { $0.0 == "aria-describedby" }.count,
      1,
      "Merged aria-describedby must not emit duplicate attributes"
    )

    // FieldView wrapping DropdownView attaches aria-describedby to the visible trigger, never the hidden input.
    let (dropdownFieldRoot, _) = try capture {
      FieldView(id: "member-role") {
        "Role"
      } description: {
        "Determines review standing."
      } input: {
        DropdownView(
          id: "member-role",
          name: "role",
          label: "",
          options: [.init(value: "envoy", display: "Envoy")]
        )
      }.build()
    }
    let dropdownAll = descendants(of: dropdownFieldRoot)
    let hiddenInput = try XCTUnwrap(
      dropdownAll.first { $0.tag == "input" && attribute("type", in: $0) == "hidden" }
    )
    XCTAssertNil(attribute("aria-describedby", in: hiddenInput))
    let trigger = try XCTUnwrap(dropdownAll.first { attribute("id", in: $0) == "member-role-trigger" })
    XCTAssertEqual(attribute("aria-describedby", in: trigger), "member-role-description")

    // Fieldset variant attaches describedby IDs to <fieldset>.
    let (fieldsetRoot, _) = try capture {
      FieldView(id: "visibility", isFieldset: true) {
        "Visibility"
      } description: {
        "Choose who can read this entry."
      } input: {
        RadioView(id: "vis-public", name: "visibility", value: "public") { "Public" }
      } helpText: {
        "Public entries appear in search."
      }.build()
    }
    XCTAssertEqual(fieldsetRoot.tag, "fieldset")
    XCTAssertEqual(attribute("aria-describedby", in: fieldsetRoot), "visibility-description visibility-help-text")
  }

  func testFieldValidationARIAPreservesDescriptionAndHelpTextAcrossErrorAddAndRemove() {
    let base = "verify-mfa-code-description verify-mfa-code-help-text"
    let errorID = "verify-mfa-code-validation-message"

    let withError = FieldValidationARIA.mergedDescribedBy([base, errorID])
    XCTAssertEqual(withError, "\(base) \(errorID)")

    // Removing the validation message preserves description and help text intact.
    let afterClear = FieldValidationARIA.removingDescribedByToken(withError, token: errorID)
    XCTAssertEqual(afterClear, base)

    // Removing when only the validation token existed returns nil cleanly.
    XCTAssertNil(FieldValidationARIA.removingDescribedByToken("  \(errorID)\t ", token: errorID))

    // Deduplicates and normalizes mixed whitespace while removing only the requested token.
    XCTAssertEqual(
      FieldValidationARIA.removingDescribedByToken("desc\t\(errorID)\nhelp  desc", token: errorID),
      "desc help"
    )
  }

  // MARK: - F27: FilterBarAria Group, Field-Scoped Value & Remove Labels

  func testFilterBarAriaHelpersProduceConsistentFieldScopedLabels() {
    XCTAssertEqual(FilterBarAria.fieldPickerLabel, "Filter field")
    XCTAssertEqual(FilterBarAria.rowLabel(for: "Status"), "Filter by Status")
    XCTAssertEqual(FilterBarAria.removeLabel(for: "Status"), "Remove Status filter")
    XCTAssertEqual(FilterBarAria.valueLabel(for: "Status"), "Status")

    XCTAssertEqual(FilterBarAria.rowLabel(for: "  "), "Filter")
    XCTAssertEqual(FilterBarAria.removeLabel(for: ""), "Remove filter")
    XCTAssertEqual(FilterBarAria.valueLabel(for: "  "), "Filter value")
  }

  func testDropdownViewHiddenLabelWiresTriggerAndListboxAriaLabelledby() throws {
    let (root, rawCSS) = try capture {
      DropdownView(
        id: "filter-status",
        name: "status",
        label: "",
        hiddenLabel: "Status",
        options: [
          .init(value: "open", display: "Open"),
          .init(value: "closed", display: "Closed"),
        ],
        placeholder: "Status",
        selectedValue: "open"
      ).build()
    }
    let all = descendants(of: root)
    let hiddenSpan = try XCTUnwrap(all.first { attribute("id", in: $0) == "filter-status-label" })
    XCTAssertEqual(hiddenSpan.tag, "span")
    XCTAssertTrue(hasClass("visually-hidden", in: hiddenSpan))
    XCTAssertEqual(hiddenSpan.render(), "<span id=\"filter-status-label\" class=\"visually-hidden\">Status</span>")

    let trigger = try XCTUnwrap(all.first { attribute("id", in: $0) == "filter-status-trigger" })
    XCTAssertEqual(attribute("aria-labelledby", in: trigger), "filter-status-label filter-status-value")

    let listbox = try XCTUnwrap(all.first { attribute("id", in: $0) == "filter-status-options" })
    XCTAssertEqual(attribute("aria-labelledby", in: listbox), "filter-status-label")

    XCTAssertTrue(compactCSS(rawCSS).contains(".dropdown-view .visually-hidden{position:absolute;"), rawCSS)
  }

  func testFilterBarViewEmitsGroupFieldValueAndRemoveLabelsAcrossAllControlFamilies() throws {
    let schema: [FilterField] = [
      .text(name: "title", label: "Title", placeholder: "Title"),
      .select(name: "status", label: "Status", options: [("open", "Open"), ("closed", "Closed")]),
      .combobox(name: "author", label: "Author", options: [("a", "Alice")], searchURL: "/search/authors"),
      .date(name: "day", label: "Day"),
      .dateRange(name: "fashionedOn", label: "Fashioned on"),
      .timeRange(name: "fashionedAt", label: "Fashioned at"),
      .numberRange(name: "tokens", label: "Tokens"),
    ]

    let (root, _) = try capture {
      FilterBarView(
        action: "/records",
        schema: schema,
        activeFilters: [
          ("title", "Hamlet"),
          ("status", "open"),
          ("author", "a"),
          ("day", "2026-10-08"),
          ("fashionedOn", "-7d.."),
          ("fashionedAt", "09:00..17:00"),
          ("tokens", "100..500"),
        ]
      ).build()
    }

    let rows = descendants(of: root).filter { hasClass("filter-bar-row", in: $0) }
    XCTAssertEqual(rows.count, 7)

    let expectedLabels = ["Title", "Status", "Author", "Day", "Fashioned on", "Fashioned at", "Tokens"]
    for (index, label) in expectedLabels.enumerated() {
      let row = rows[index]
      XCTAssertEqual(attribute("role", in: row), "group")
      XCTAssertEqual(attribute("aria-label", in: row), "Filter by \(label)")

      let rowAll = descendants(of: row)

      // Field picker carries visually hidden "Filter field" label wired to trigger.
      let picker = try XCTUnwrap(rowAll.first { hasClass("filter-bar-field-picker", in: $0) })
      let pickerAll = descendants(of: picker)
      let pickerLabel = try XCTUnwrap(pickerAll.first { hasClass("visually-hidden", in: $0) })
      XCTAssertTrue(pickerLabel.render().contains(">Filter field</span>"))
      let pickerLabelID = try XCTUnwrap(attribute("id", in: pickerLabel))
      let pickerTrigger = try XCTUnwrap(pickerAll.first { hasClass("dropdown-trigger", in: $0) })
      XCTAssertTrue((attribute("aria-labelledby", in: pickerTrigger) ?? "").contains(pickerLabelID))

      // Every non-first row's remove button names its active field.
      if index > 0 {
        let removeBtn = try XCTUnwrap(rowAll.first { hasClass("filter-bar-remove-btn", in: $0) })
        XCTAssertEqual(attribute("aria-label", in: removeBtn), "Remove \(label) filter")
      }
    }

    // Row 0 (text): input carries aria-label="Title".
    let textWrapper = try XCTUnwrap(descendants(of: rows[0]).first { hasClass("filter-bar-value-input", in: $0) })
    let textInput = try XCTUnwrap(
      descendants(of: textWrapper).first { $0.tag == "input" && hasClass("text-input-input", in: $0) }
    )
    XCTAssertEqual(attribute("aria-label", in: textInput), "Title")

    // Row 1 (select): visually hidden "Status" label + trigger aria-labelledby="...-label ...-value".
    let selectWrapper = try XCTUnwrap(descendants(of: rows[1]).first { hasClass("filter-bar-value-select", in: $0) })
    let selectAll = descendants(of: selectWrapper)
    let selectHiddenLabel = try XCTUnwrap(selectAll.first { hasClass("visually-hidden", in: $0) })
    XCTAssertTrue(selectHiddenLabel.render().contains(">Status</span>"))
    let selectLabelID = try XCTUnwrap(attribute("id", in: selectHiddenLabel))
    let selectTrigger = try XCTUnwrap(selectAll.first { hasClass("dropdown-trigger", in: $0) })
    let selectLabelledBy = try XCTUnwrap(attribute("aria-labelledby", in: selectTrigger))
    XCTAssertTrue(selectLabelledBy.contains(selectLabelID))
    XCTAssertTrue(selectLabelledBy.contains("-value"))

    // Row 2 (combobox): input carries aria-label="Author".
    let comboboxWrapper = try XCTUnwrap(descendants(of: rows[2]).first { hasClass("filter-bar-value-input", in: $0) })
    let comboboxInput = try XCTUnwrap(
      descendants(of: comboboxWrapper).first { $0.tag == "input" && attribute("role", in: $0) == "combobox" }
    )
    XCTAssertEqual(attribute("aria-label", in: comboboxInput), "Author")

    // Row 3 (date): combobox trigger carries aria-label="Day".
    let dateWrapper = try XCTUnwrap(descendants(of: rows[3]).first { hasClass("filter-bar-value-input", in: $0) })
    let dateInput = try XCTUnwrap(
      descendants(of: dateWrapper).first { $0.tag == "input" && attribute("role", in: $0) == "combobox" }
    )
    XCTAssertEqual(attribute("aria-label", in: dateInput), "Day")

    // Row 4 (dateRange): combobox trigger carries aria-label="Fashioned on".
    let dateRangeWrapper = try XCTUnwrap(descendants(of: rows[4]).first { hasClass("filter-bar-value-input", in: $0) })
    let dateRangeInput = try XCTUnwrap(
      descendants(of: dateRangeWrapper).first { $0.tag == "input" && attribute("role", in: $0) == "combobox" }
    )
    XCTAssertEqual(attribute("aria-label", in: dateRangeInput), "Fashioned on")

    // Row 5 (timeRange): combobox trigger carries aria-label="Fashioned at".
    let timeRangeWrapper = try XCTUnwrap(descendants(of: rows[5]).first { hasClass("filter-bar-value-input", in: $0) })
    let timeRangeInput = try XCTUnwrap(
      descendants(of: timeRangeWrapper).first { $0.tag == "input" && attribute("role", in: $0) == "combobox" }
    )
    XCTAssertEqual(attribute("aria-label", in: timeRangeInput), "Fashioned at")

    // Row 6 (numberRange): combobox trigger carries aria-label="Tokens".
    let numberRangeWrapper = try XCTUnwrap(descendants(of: rows[6]).first { hasClass("filter-bar-value-input", in: $0) })
    let numberRangeInput = try XCTUnwrap(
      descendants(of: numberRangeWrapper).first { $0.tag == "input" && attribute("role", in: $0) == "combobox" }
    )
    XCTAssertEqual(attribute("aria-label", in: numberRangeInput), "Tokens")

    // Client-side FilterBarView uses the shared FilterBarAria helpers for dynamically created & swapped rows.
    let filterBarSource = try sourceText(for: "FilterBarView.swift")
    XCTAssertTrue(filterBarSource.contains("syncRowAria(row: row, fieldLabel: entry.label)"))
    XCTAssertTrue(filterBarSource.contains("row.setAttribute(.role, .group)"))
    XCTAssertTrue(filterBarSource.contains("FilterBarAria.rowLabel(for: field.label)"))
    XCTAssertTrue(filterBarSource.contains("FilterBarAria.removeLabel(for: field.label)"))
    XCTAssertTrue(filterBarSource.contains("FilterBarAria.fieldPickerLabel"))
    XCTAssertTrue(filterBarSource.contains("FilterBarAria.valueLabel(for: entry.label)"))
  }
}
