import DOMBuilder
import Foundation
import HTMLBuilder
import XCTest
@testable import WebComponents

/// Verifies explicit `dispose(in:)` across all six dynamic filter control
/// families (`DatePicker`, `Combobox`, `TimeInput`, `NumberRangeInput`,
/// `Dropdown`, `TextInput`), `FilterControlLifecycle` mounted-state and
/// pruning semantics, and `FilterBarView`'s dispose-before-remove and
/// insert-before-hydrate ordering.
final class FilterControlDisposalTests: XCTestCase {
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

  private func slice(_ source: String, from startMarker: String, to endMarker: String) throws -> String {
    let start = try XCTUnwrap(source.range(of: startMarker), "Missing start marker: \(startMarker)")
    let tail = source[start.lowerBound...]
    let end = try XCTUnwrap(tail.range(of: endMarker), "Missing end marker: \(endMarker)")
    return String(source[start.lowerBound..<end.lowerBound])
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

  private func attribute(_ name: String, in element: DOM.Element) -> String? {
    element.attributes.first { $0.0 == name }?.1
  }

  func testLastControlIsPrunedBeforeAnEmptyDocumentCanReturn() throws {
    for name in ["DatePicker", "TimeInput", "NumberRangeInput", "TextInput"] {
      let source = try sourceText(for: "\(name)View.swift")
      let beforePresenceCheck = try slice(
        source, from: "public static func hydrateIfPresent()", to: "guard document.querySelector(")
      XCTAssertTrue(beforePresenceCheck.contains("instance?.pruneDisconnectedInstances()"), name)
    }
    let fragment = try slice(
      sourceText(for: "TextInputView.swift"),
      from: "public static func hydrate(in root:", to: "for textInput in root.querySelectorAll")
    XCTAssertTrue(fragment.contains("hydrator.pruneDisconnectedInstances()"))
  }

  func testFragmentReplacementPrunesEvenWithoutReplacementControls() throws {
    let host = try sourceText(for: "FragmentHostView.swift")
    let swap = try slice(host, from: "private static func hydrate(_ host:", to: "private static func bind(")
    for name in ["DatePicker", "TimeInput", "NumberRangeInput"] {
      XCTAssertTrue(swap.contains("\(name)Hydration.hydrateIfPresent()"))
    }
    XCTAssertTrue(swap.contains("TooltipHydration.releaseDisconnected()"))
    let beforeSelect = try slice(swap, from: "MenuItemHydration.hydrate(in: host)", to: "SelectHydration.hydrate(in: host)")
    XCTAssertTrue(beforeSelect.contains("MenuHydration.hydrate(in: host)"))
    let replace = try slice(host, from: "if preserveContent {", to: "host.replaceChildren([banner])")
    XCTAssertTrue(replace.contains("FilterBarHydration.disposeControls(in: host)"))
    let afterReplace = try slice(host, from: "host.replaceChildren([banner])", to: "private static func hydrate(_ host:")
    for name in ["MenuItem", "Menu", "Select", "Table"] {
      XCTAssertTrue(afterReplace.contains("\(name)Hydration.pruneDisconnected()"))
    }
  }

  func testFragmentMenusAndSelectsReleasePageAndFragmentInstances() throws {
    for name in ["MenuItem", "Menu", "Select"] {
      let source = try sourceText(for: "\(name)View.swift")
      let pruning = try slice(source, from: "static func pruneDisconnected()", to: "public static func hydrate(in root:")
      XCTAssertTrue(pruning.contains("instance?.instances.removeAll"), name)
      XCTAssertTrue(pruning.contains("fragments.removeAll"), name)
    }
    let select = try sourceText(for: "SelectView.swift")
    let disposal = try slice(select, from: "func dispose()", to: "private func showRequiredError")
    XCTAssertTrue(disposal.contains("validation.form.removeEventListener(.submit, validation.listener)"))
    XCTAssertTrue(disposal.contains("clearTimeout(blurTimer)"))
    XCTAssertTrue(disposal.contains("Self.openSelects.removeAll"))
  }

  // MARK: - FilterControlLifecycle State Machine

  func testLifecycleMountedOnRegistrationPrunesWithoutInterveningHydration() {
    var lifecycle = FilterControlLifecycle(initiallyConnected: true)
    XCTAssertTrue(lifecycle.everConnected)
    XCTAssertFalse(lifecycle.disposed)

    // Still connected: never pruned.
    XCTAssertFalse(lifecycle.shouldPrune(isConnected: true))

    // Detached without any other hydration occurring while connected: pruned immediately.
    XCTAssertTrue(lifecycle.shouldPrune(isConnected: false))
  }

  func testLifecycleExplicitDisposalCoversNeverConnectedDetachedControls() {
    var lifecycle = FilterControlLifecycle(initiallyConnected: false)
    XCTAssertFalse(lifecycle.everConnected)
    XCTAssertFalse(lifecycle.disposed)

    // Passive pruning does not drop a freshly constructed detached control before mount.
    XCTAssertFalse(lifecycle.shouldPrune(isConnected: false))

    // Explicit disposal targeting the control or an ancestor always matches,
    // even if `everConnected` is still false.
    XCTAssertTrue(lifecycle.shouldDispose(targetMatches: true, isConnected: false))

    // Unrelated connected control is untouched.
    XCTAssertFalse(lifecycle.shouldDispose(targetMatches: false, isConnected: true))
    // Observing it connected flipped `everConnected` to true, so later detachment prunes it.
    XCTAssertTrue(lifecycle.everConnected)
    XCTAssertTrue(lifecycle.shouldDispose(targetMatches: false, isConnected: false))
  }

  func testLifecycleMarkDisposedIsIdempotentAndForcesFuturePruning() {
    var lifecycle = FilterControlLifecycle(initiallyConnected: true)
    XCTAssertTrue(lifecycle.markDisposed())
    XCTAssertTrue(lifecycle.disposed)
    XCTAssertFalse(lifecycle.markDisposed())

    XCTAssertTrue(lifecycle.shouldPrune(isConnected: true))
    XCTAssertTrue(lifecycle.shouldDispose(targetMatches: false, isConnected: true))
  }

  func testLifecycleNoteConnectedTransitionsDetachedControlToPrunable() {
    var lifecycle = FilterControlLifecycle(initiallyConnected: false)
    lifecycle.noteConnected(false)
    XCTAssertFalse(lifecycle.everConnected)
    XCTAssertFalse(lifecycle.shouldPrune(isConnected: false))

    lifecycle.noteConnected(true)
    XCTAssertTrue(lifecycle.everConnected)
    XCTAssertTrue(lifecycle.shouldPrune(isConnected: false))
  }

  // MARK: - All Six Control Families Expose dispose(in:) & Clean Registries/Markers

  func testAllSixControlHydratorsExposeDisposeInRootAndCleanMarkersAndRegistries() throws {
    let datePicker = try sourceText(for: "DatePickerView.swift")
    XCTAssertTrue(datePicker.contains("public static func dispose(in root: DOM.Element)"))
    XCTAssertTrue(datePicker.contains("FilterControlLifecycle(initiallyConnected: root.isConnected)"))
    XCTAssertTrue(datePicker.contains("root.id == target.id || target.contains(root)"))
    XCTAssertTrue(datePicker.contains("close(returnFocus: false)"))
    XCTAssertTrue(datePicker.contains("DatePickerInstance.disposeOpened(in: root)"))
    XCTAssertTrue(datePicker.contains("root.removeAttribute(data(\"hydrated\"))"))

    let combobox = try sourceText(for: "ComboboxView.swift")
    XCTAssertTrue(combobox.contains("public static func dispose(in root: DOM.Element)"))
    XCTAssertTrue(combobox.contains("FilterControlLifecycle(initiallyConnected: root.isConnected)"))
    XCTAssertTrue(combobox.contains("root.id == target.id || target.contains(root)"))
    XCTAssertTrue(combobox.contains("cancelSearch()"))
    XCTAssertTrue(combobox.contains("ComboboxInstance.opened = keptOpened"))
    XCTAssertTrue(combobox.contains("bound = keptBound"))
    XCTAssertTrue(combobox.contains("root.removeAttribute(data(\"hydrated\"))"))
    XCTAssertTrue(combobox.contains("deferHydration: Bool = false"))

    let timeInput = try sourceText(for: "TimeInputView.swift")
    XCTAssertTrue(timeInput.contains("public static func dispose(in root: DOM.Element)"))
    XCTAssertTrue(timeInput.contains("FilterControlLifecycle(initiallyConnected: root.isConnected)"))
    XCTAssertTrue(timeInput.contains("root.id == target.id || target.contains(root)"))
    XCTAssertTrue(timeInput.contains("close(returnFocus: false)"))
    XCTAssertTrue(timeInput.contains("TimeInputInstance.disposeOpened(in: root)"))
    XCTAssertTrue(timeInput.contains("root.removeAttribute(data(\"hydrated\"))"))

    let numberRange = try sourceText(for: "NumberRangeInputView.swift")
    XCTAssertTrue(numberRange.contains("public static func dispose(in root: DOM.Element)"))
    XCTAssertTrue(numberRange.contains("FilterControlLifecycle(initiallyConnected: root.isConnected)"))
    XCTAssertTrue(numberRange.contains("root.id == target.id || target.contains(root)"))
    XCTAssertTrue(numberRange.contains("window.clearTimeout(focusOutTimer)"))
    XCTAssertTrue(numberRange.contains("close(returnFocus: false)"))
    XCTAssertTrue(numberRange.contains("NumberRangeInputInstance.disposeOpened(in: root)"))
    XCTAssertTrue(numberRange.contains("root.removeAttribute(data(\"hydrated\"))"))

    let dropdown = try sourceText(for: "DropdownView.swift")
    XCTAssertTrue(dropdown.contains("public static func dispose(in root: DOM.Element)"))
    XCTAssertTrue(dropdown.contains("FilterControlLifecycle(initiallyConnected: container.isConnected)"))
    XCTAssertTrue(dropdown.contains("if rootID == target.id { return true }"))
    XCTAssertTrue(dropdown.contains("container.id == target.id || target.contains(container)"))
    XCTAssertTrue(dropdown.contains("clearTimeout(searchTimer)"))
    XCTAssertTrue(dropdown.contains("private static nonisolated(unsafe) var registry: [Int32: DropdownInstance] = [:]"))
    XCTAssertTrue(dropdown.contains("if let dropdown = registry.removeValue(forKey: id)"))
    XCTAssertTrue(dropdown.contains("DropdownInstance.opened = disposeMatching(in: DropdownInstance.opened, root: root)"))
    XCTAssertTrue(dropdown.contains("container?.removeAttribute(\"data-dropdown-hydrated\")"))
    XCTAssertTrue(dropdown.contains("element.hasAttribute(\"data-dropdown-container\")"))

    let textInput = try sourceText(for: "TextInputView.swift")
    XCTAssertTrue(textInput.contains("public static func dispose(in root: DOM.Element)"))
    XCTAssertTrue(textInput.contains("FilterControlLifecycle(initiallyConnected: textInput.isConnected)"))
    XCTAssertTrue(textInput.contains("textInput.id == target.id || target.contains(textInput)"))
    XCTAssertTrue(textInput.contains("textInput.removeAttribute(data(\"text-input-hydrated\"))"))
  }

  // MARK: - FilterBarView Dispose-Before-Remove & Insert-Before-Hydrate

  func testFilterBarDisposesAllSixControlFamiliesAndTooltipsBeforeEveryRemoval() throws {
    let filterBar = try sourceText(for: "FilterBarView.swift")

    let disposeHelper = try slice(
      filterBar,
      from: "public static func disposeControls(in subtree: DOM.Element)",
      to: "private func bind(in root: DOM.Element)")
    XCTAssertTrue(disposeHelper.contains("TooltipHydration.release(in: subtree)"))
    XCTAssertTrue(disposeHelper.contains("DatePickerHydration.dispose(in: subtree)"))
    XCTAssertTrue(disposeHelper.contains("ComboboxHydration.dispose(in: subtree)"))
    XCTAssertTrue(disposeHelper.contains("TimeInputHydration.dispose(in: subtree)"))
    XCTAssertTrue(disposeHelper.contains("NumberRangeInputHydration.dispose(in: subtree)"))
    XCTAssertTrue(disposeHelper.contains("DropdownHydration.dispose(in: subtree)"))
    XCTAssertTrue(disposeHelper.contains("TextInputHydration.dispose(in: subtree)"))

    let replaceBody = try slice(
      filterBar,
      from: "private func replaceValueInput(",
      to: "private func optionsForField(")
    let firstDispose = try XCTUnwrap(replaceBody.range(of: "disposeControls(in: existing)"))
    let firstRemove = try XCTUnwrap(replaceBody.range(of: "existing.remove()"))
    let firstForget = try XCTUnwrap(replaceBody.range(of: "existing.forgetIfDetached()"))
    XCTAssertLessThan(firstDispose.lowerBound, firstRemove.lowerBound)
    XCTAssertLessThan(firstRemove.lowerBound, firstForget.lowerBound)

    let removeRowBody = try slice(
      filterBar,
      from: "private func removeRow(",
      to: "private func buildNewRow(")
    let rowDispose = try XCTUnwrap(removeRowBody.range(of: "disposeControls(in: row)"))
    let rowRemove = try XCTUnwrap(removeRowBody.range(of: "row.remove()"))
    let rowForget = try XCTUnwrap(removeRowBody.range(of: "row.forgetIfDetached()"))
    XCTAssertLessThan(rowDispose.lowerBound, rowRemove.lowerBound)
    XCTAssertLessThan(rowRemove.lowerBound, rowForget.lowerBound)
  }

  func testFilterBarInsertsDynamicControlsIntoLiveDOMBeforeHydrating() throws {
    let filterBar = try sourceText(for: "FilterBarView.swift")

    // Factories inside FilterBarView never hydrate while detached.
    let buildValueBody = try slice(
      filterBar,
      from: "private func buildValueControl(",
      to: "private func hydrateValueControl(")
    XCTAssertFalse(buildValueBody.contains("hydrator: datePickerHydration"))
    XCTAssertFalse(buildValueBody.contains("hydrator: timeInputHydration"))
    XCTAssertFalse(buildValueBody.contains("hydrator: textInputHydration"))
    XCTAssertFalse(buildValueBody.contains("hydrator: dropdownHydration"))
    XCTAssertTrue(buildValueBody.contains("deferHydration: true"))

    let buildRowBody = try slice(
      filterBar,
      from: "private func buildNewRow(",
      to: "private func numberRangeInput(")
    XCTAssertFalse(buildRowBody.contains("hydrator: dropdownHydration"))
    XCTAssertTrue(buildRowBody.contains("hydrator: nil"))

    let numberRangeBody = try slice(
      filterBar,
      from: "private func numberRangeInput(",
      to: "private func hydrateNumberRangeInput(")
    XCTAssertFalse(numberRangeBody.contains("hydrator: numberRangeInputHydration"))
    XCTAssertFalse(numberRangeBody.contains("textInputHydration.hydrate("))
    XCTAssertTrue(numberRangeBody.contains("hydrator: nil"))

    // `replaceValueInput` inserts into the row BEFORE hydrating the control & tooltips.
    let replaceBody = try slice(
      filterBar,
      from: "private func replaceValueInput(",
      to: "private func optionsForField(")
    let insertRange = try XCTUnwrap(replaceBody.range(of: "row.insertBefore(control, addOrRemoveBtn)"))
    let hydrateControlRange = try XCTUnwrap(replaceBody.range(of: "hydrateValueControl(control, for: entry)"))
    let hydrateTooltipRange = try XCTUnwrap(replaceBody.range(of: "TooltipHydration.hydrate(in: control)"))
    XCTAssertLessThan(insertRange.lowerBound, hydrateControlRange.lowerBound)
    XCTAssertLessThan(hydrateControlRange.lowerBound, hydrateTooltipRange.lowerBound)

    // `addRow` inserts the row into the grid BEFORE hydrating the picker, value control, and tooltips.
    let addRowBody = try slice(
      filterBar,
      from: "private func addRow()",
      to: "private func wireRemoveButton(")
    let gridInsert = try XCTUnwrap(addRowBody.range(of: "grid.insertBefore(row, applyBtn)"))
    let gridAppend = try XCTUnwrap(addRowBody.range(of: "grid.appendChild(row)"))
    let pickerHydrate = try XCTUnwrap(addRowBody.range(of: "dropdownHydration.hydrate(element: built.picker)"))
    let valueHydrate = try XCTUnwrap(addRowBody.range(of: "hydrateValueControl(built.valueControl, for: nextField)"))
    let rowTooltipHydrate = try XCTUnwrap(addRowBody.range(of: "TooltipHydration.hydrate(in: row)"))
    XCTAssertLessThan(gridInsert.lowerBound, pickerHydrate.lowerBound)
    XCTAssertLessThan(gridAppend.lowerBound, pickerHydrate.lowerBound)
    XCTAssertLessThan(pickerHydrate.lowerBound, valueHydrate.lowerBound)
    XCTAssertLessThan(valueHydrate.lowerBound, rowTooltipHydrate.lowerBound)
  }

  // MARK: - SSR Regression Across All FilterField Control Families

  func testFilterBarSSRRendersAllFilterControlFamiliesCleanly() throws {
    let schema: [FilterField] = [
      .text(name: "title", label: "Title", placeholder: "Title"),
      .select(name: "status", label: "Status", options: [("open", "Open"), ("closed", "Closed")]),
      .combobox(name: "author", label: "Author", options: [("a", "Alice")], searchURL: "/search/authors"),
      .date(name: "day", label: "Day"),
      .dateRange(name: "created", label: "Created"),
      .timeRange(name: "time", label: "Time"),
      .numberRange(name: "tokens", label: "Tokens"),
    ]

    var node: DOM.Node?
    _ = HTMLGlobalStyle.collecting {
      node = FilterBarView(
        action: "/records",
        schema: schema,
        activeFilters: [
          ("title", "Hamlet"),
          ("status", "open"),
          ("author", "a"),
          ("day", "2026-10-08"),
          ("created", "-7d.."),
          ("time", "09:00..17:00"),
          ("tokens", "100..500"),
        ]
      ).build()
    }
    let root = try XCTUnwrap(node as? DOM.Element)
    let nodes = descendants(of: root)
    let rows = nodes.filter { (attribute("class", in: $0) ?? "").split(separator: " ").contains("filter-bar-row") }
    XCTAssertEqual(rows.count, 7)

    let grid = try XCTUnwrap(
      nodes.first { (attribute("class", in: $0) ?? "").split(separator: " ").contains("filter-bar-grid") })
    let schemaJSON = try XCTUnwrap(attribute("data-schema", in: grid))
    for fieldType in ["text", "select", "combobox", "date", "daterange", "timerange", "numberrange"] {
      XCTAssertTrue(schemaJSON.contains("\"type\":\"\(fieldType)\""), "Missing \(fieldType) in \(schemaJSON)")
    }
  }
}
