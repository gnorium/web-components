import Foundation
import XCTest
@testable import WebComponents

final class InteractiveHydrationTests: XCTestCase {
  func testReaderGutterUsesTheInsideBorderEdge() {
    let left = 90.25
    let code = 123.75
    for border in [0.0, 1.0, 1.5] {
      let gutter = PassageDiffAlignment.gutter(codeLeft: code, boxLeft: left, borderStart: border)
      XCTAssertEqual(left + border + gutter, code)
    }
    XCTAssertEqual(PassageDiffAlignment.gutter(codeLeft: left, boxLeft: left, borderStart: 1), 0)
  }

  func testOrdinaryDiffShiftStopsAtZeroGapAndCanRecover() {
    var shift = PassageDiffAlignment.shift(current: 0, delta: -17)
    XCTAssertEqual(shift, -8)
    for _ in 0..<60 {
      shift = PassageDiffAlignment.shift(current: shift, delta: -9)
    }
    XCTAssertEqual(shift, -8)
    XCTAssertEqual(PassageDiffAlignment.shift(current: shift, delta: 11.5), 3.5)
  }

  func testLiveEditorCountMatchesLaidOutLinesIncludingFinalBlankLine() {
    for text in ["", "abc", "\n", "a\n", "a\n\n", "🌍\nβ\n", "a\r\nb"] {
      XCTAssertEqual(CodeLines.count(in: text), CodeLines.lines(of: text).count)
    }
  }

  func testEmptyComboboxAnswerStillOwnsTheListUntilCancellation() {
    var search = ComboboxSearch()
    let request = search.begin()
    XCTAssertFalse(search.hasResponse)
    XCTAssertTrue(search.receive(query: "zzz", sequence: request, currentQuery: "zzz"))
    XCTAssertTrue(search.hasResponse)
    XCTAssertFalse(search.matches(""))
    _ = search.begin()
    XCTAssertFalse(search.hasResponse)
    XCTAssertFalse(search.receive(query: "zzz", sequence: request, currentQuery: "zzz"))
    XCTAssertFalse(search.hasResponse)
  }

  func testTabStopsExcludeProgrammaticAndInvisibleTargets() {
    XCTAssertTrue(TabFocus.isTabStop(tabIndex: nil, visibility: "visible"))
    XCTAssertTrue(TabFocus.isTabStop(tabIndex: "0", visibility: "visible"))
    XCTAssertFalse(TabFocus.isTabStop(tabIndex: "-1", visibility: "visible"))
    XCTAssertFalse(TabFocus.isTabStop(tabIndex: " -2 ", visibility: "visible"))
    XCTAssertFalse(TabFocus.isTabStop(tabIndex: "0", visibility: "hidden"))
    XCTAssertFalse(TabFocus.isTabStop(tabIndex: nil, visibility: "collapse"))
  }

  // The native test target cannot instantiate the browser bridge. Check the
  // client entry points and event wiring alongside the shared logic above.
  private func source(_ name: String) throws -> String {
    let url = URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
      .appendingPathComponent("Sources/WebComponents/\(name).swift")
    return try String(contentsOf: url, encoding: .utf8)
  }

  private func section(_ text: String, from start: String, to end: String) throws -> Substring {
    let first = try XCTUnwrap(text.range(of: start), start)
    let last = try XCTUnwrap(text[first.upperBound...].range(of: end), end)
    return text[first.lowerBound..<last.lowerBound]
  }

  func testReaderPresentationCannotWriteAGapShiftOrRepeatStyleWrites() throws {
    let sync = try source("PassageDiffSyncView")
    let writer = try section(sync, from: "private func setStyle(", to: "private func setGutter(")
    XCTAssertTrue(writer.contains("guard !stringEquals(current, value) else { return }"))
    let gutter = try section(sync, from: "private func setGutter(", to: "func presentation()")
    XCTAssertTrue(gutter.contains(#"removeProperty("--passage-shift")"#))
    let layout = try section(sync, from: "func presentation()", to: "func schedulePresentation()")
    XCTAssertFalse(layout.contains(".style.setProperty("))
    let reader = try section(layout, from: "if box.closest(\".frame-diff-view", to: "} else if")
    XCTAssertTrue(reader.contains("border-inline-start-width"))
    XCTAssertTrue(reader.contains("setGutter(gutter)"))
    XCTAssertFalse(reader.contains("--passage-shift"))
  }

  func testDynamicAccordionReusesControllerWithoutFollowingFragment() throws {
    let accordion = try source("AccordionView")
    let initializer = try section(accordion, from: "public init(followFragment: Bool = true)", to: "private static nonisolated")
    XCTAssertTrue(initializer.contains("if followFragment {"))
    XCTAssertTrue(initializer.contains("Self.followFragment()"))
    let single = try section(accordion, from: "public static func hydrate(_ element:", to: "public static func hydrate(in root:")
    let group = try section(accordion, from: "public static func hydrate(in root:", to: "private func hydrateAllAccordions()")
    for body in [single, group] {
      XCTAssertTrue(body.contains("current ?? AccordionHydration(followFragment: false)"))
      XCTAssertFalse(body.contains("followFragment()"))
    }
    XCTAssertTrue(single.contains("hydration.hydrate(element)"))
    XCTAssertTrue(group.contains(#"root.querySelectorAll(".accordion-view")"#))
    XCTAssertTrue(accordion.contains(#"element.getAttribute(data("accordion-hydrated"))"#))
  }

  func testComboboxPressCannotTransferAcrossReusedResultIDs() throws {
    let combo = try source("ComboboxView")
    XCTAssertTrue(combo.contains("self.pressed = option.id"))
    XCTAssertTrue(combo.contains("option.id == self.pressed"))
    XCTAssertTrue(combo.contains("if searchState.hasResponse { showOwn() }"))
  }

  func testNestedTablesKeepTheirRowsAndReleaseDragListeners() throws {
    let table = try source("TableView")
    XCTAssertTrue(table.contains(#"tbodyEl.querySelectorAll(":scope > tr")"#))
    XCTAssertFalse(table.contains(#"tbodyEl.querySelectorAll("tr")"#))
    XCTAssertTrue(table.contains(#"owned("input[name='row-selection']")"#))
    XCTAssertTrue(table.contains(#"owned(".table-sort-button")"#))
    XCTAssertTrue(table.contains(#"$0.closest(".table-view")?.id == table.id"#))
    let dispose = try section(table, from: "fileprivate func dispose()", to: "private func stopResize()")
    XCTAssertTrue(dispose.contains("stopResize()"))
    XCTAssertTrue(dispose.contains("in groupTimers"))
    XCTAssertTrue(dispose.contains("in subrowTimers"))
    XCTAssertTrue(table.contains("table.dispose()"))
  }

  func testInitialTableSortPreservesTheRequestedPage() throws {
    let table = try source("TableView")
    let setup = try section(table, from: "public init(table: DOM.Element)", to: "private func bindEvents()")
    XCTAssertTrue(setup.contains("applySort(columnID: sortColumn, direction: sortOrder, initial: true)"))
    XCTAssertTrue(setup.contains("goToPage(currentPage, emitEvent: false)"))
    let sorting = try section(table, from: "private func applySort(", to: "private func paginationMetrics()")
    XCTAssertTrue(sorting.contains("if !initial { goToPage(1) }"))
  }

  func testTabObserversAreReleasedAndDisabledPreferencesIgnored() throws {
    let tabs = try source("TabsView")
    XCTAssertTrue(tabs.contains("list.unobserveResize(resizeHandle)"))
    XCTAssertTrue(tabs.contains("list.unobserveResize(pillResizeHandle)"))
    XCTAssertTrue(tabs.contains(#"guard !isTabDisabled(button), stringEquals(button.getAttribute(data("tab-name")) ?? "", saved)"#))
  }

  func testOverlayKeyboardHandlersShareTabStopsAndHonorConsumedEvents() throws {
    for view in ["DialogSheetView", "SearchMenuView", "TooltipView"] {
      let body = try source(view)
      XCTAssertTrue(body.contains("TabFocus.stops(in:"), view)
      XCTAssertTrue(body.contains("!event.defaultPrevented"), view)
    }
    XCTAssertTrue(try source("Support/TabFocus").contains(":not(:disabled)"))
    let sheet = try source("DialogSheetView")
    XCTAssertTrue(sheet.contains("guard !listening else { return }"))
    XCTAssertTrue(sheet.contains("openStack.last?.key(event)"))
    XCTAssertFalse(sheet.contains("document.addEventListener(.keydown) { [self]"))
    let close = try section(source("DialogView"), from: "dialog.addEventListener(.close)", to: "self.opener = nil")
    XCTAssertTrue(close.contains(#"guard !self.dialog.hasAttribute("open")"#))
  }

  func testNonmodalPopoverClosesWhenTabLeavesItsOpener() throws {
    let popover = try source("PopoverView")
    XCTAssertTrue(popover.contains("document.addEventListener(.focusout)"))
    let focus = try section(popover, from: "func handleFocusOut(", to: "func handleOutsideClick(")
    XCTAssertTrue(focus.contains("opener?.contains(previous) == true"))
    XCTAssertTrue(focus.contains("opener?.contains(next) != true"))
    XCTAssertTrue(focus.contains("closePopover(restoreFocus: false)"))
  }

  func testLookupBindsNativeFieldAndFocusesAnActionableChip() throws {
    let lookup = try source("MultiselectLookupView")
    XCTAssertTrue(lookup.contains(#"querySelector("input.text-input-input") as? HTML.HTMLInputElement"#))
    XCTAssertTrue(lookup.contains("stringIsEmpty(input.value)"))
    XCTAssertTrue(lookup.contains(#"querySelectorAll(".chip-button:not(:disabled)").last"#))
    XCTAssertTrue(lookup.contains("MenuHydration.handleKeydown(in: menu, key: key)"))
    XCTAssertTrue(lookup.contains("instances.removeAll { $0.pruneIfDisconnected() }"))
    let menu = try source("MenuView")
    XCTAssertTrue(menu.contains(#"$0.closest(".menu-view")?.id == menu.id"#))
    XCTAssertTrue(menu.contains("!self.isItemDisabled(item)"))
  }
}
