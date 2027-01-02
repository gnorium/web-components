import Foundation
import XCTest
@testable import WebComponents

final class InteractiveHydrationTests: XCTestCase {
  func testLookupNavigationSkipsDisabledOptionsInBothDirections() throws {
    let disabled = [true, false, true, false, true]
    func move(_ key: String, from index: Int?) throws -> Int? {
      let movement = try XCTUnwrap(LookupNavigation(key: key))
      return movement.destination(from: index, count: disabled.count) { disabled[$0] }
    }
    XCTAssertEqual(try move("ArrowDown", from: nil), 1)
    XCTAssertEqual(try move("ArrowUp", from: nil), 3)
    XCTAssertEqual(try move("ArrowDown", from: 1), 3)
    XCTAssertEqual(try move("ArrowDown", from: 3), 1)
    XCTAssertEqual(try move("ArrowUp", from: 1), 3)
    XCTAssertEqual(try move("Home", from: 3), 1)
    XCTAssertEqual(try move("End", from: 1), 3)
    XCTAssertNil(LookupNavigation(key: "Tab"))
    for movement in [LookupNavigation.first, .last, .next, .previous] {
      XCTAssertNil(movement.destination(from: nil, count: 4) { _ in true })
      XCTAssertNil(movement.destination(from: nil, count: 0) { _ in
        XCTFail("An empty menu has no candidates")
        return false
      })
    }
  }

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

  private func section(_ text: String, from start: String, to end: String) throws -> String {
    let first = try XCTUnwrap(text.range(of: start), start)
    let last = try XCTUnwrap(text[first.upperBound...].range(of: end), end)
    return String(text[first.lowerBound..<last.lowerBound])
  }

  func testValidationExcludesInertAndNativelyDisabledControls() throws {
    let validation = try source("FieldValidationMessageView")
    let eligibility = try section(validation, from: "static func isEnabled(", to: "static func message(")
    XCTAssertTrue(eligibility.contains(#"control.hasAttribute("disabled")"#))
    XCTAssertTrue(eligibility.contains(#"control.closest("[inert]")"#))
    // Comparing the matched node leaves a first legend's enabled descendants alone.
    XCTAssertTrue(eligibility.contains(#"control.closest(":disabled")?.id != control.id"#))
    XCTAssertTrue(eligibility.contains("guard isEnabled(control)"))
    for name in ["DropdownView", "NumberRangeInputView"] {
      XCTAssertTrue(try source(name).contains("FieldValidationHydration.isEnabled(field)"), name)
    }
  }

  func testUnlockPreservesNestedLocksAndSummaryInspectionControls() throws {
    let region = try source("Support/DisabledRegion")
    let unlock = try section(region, from: "for taken in", to: #"taken.removeAttribute("inert")"#)
    XCTAssertTrue(unlock.contains(#"parentElement?.closest("[data-disabled-region='true']")"#))
    let summary = try section(region, from: "for control in summary", to: "shut(control)")
    XCTAssertTrue(summary.contains(#"control.closest("[data-disabled-region-allow='true']")"#))
  }

  func testMenuPressAndDisabledActivationGuards() throws {
    let menu = try source("MenuButtonView")
    let press = try section(menu, from: "menuButton.addEventListener(.mousedown", to: "self.pointerDownInside = true")
    XCTAssertTrue(press.contains("guard self.isOpen"))
    let open = try section(menu, from: "private func openMenu(", to: "focusFirstItem()")
    XCTAssertTrue(open.contains("pointerDownInside = false"))
    XCTAssertTrue(open.contains("focusLastItem()"))
    let select = try section(menu, from: "guard !isItemDisabled(item) else", to: "return")
    XCTAssertTrue(select.contains("event?.preventDefault()"))
    let triggerInit = try section(menu, from: "init(menuButton: DOM.Element)", to: "bindEvents()")
    XCTAssertTrue(triggerInit.contains(#"stringEquals(triggerEl.tagName, "BUTTON")"#))
    XCTAssertTrue(triggerInit.contains(#"triggerEl?.querySelector("button")"#))
    let triggerKeys = try section(menu, from: "private func handleTriggerKeydown", to: "private func handleMenuItemKeydown")
    let arrowUp = try section(triggerKeys, from: #""ArrowUp""#, to: #""Escape""#)
    XCTAssertTrue(arrowUp.contains("openMenu(focusLast: true)"))
    XCTAssertTrue(arrowUp.contains("focusLastItem()"))
  }

  func testCoveredDropdownIgnoresKeydownBeforeMovingFocus() throws {
    let dropdown = try section(source("DropdownView"), from: "private func pressed(", to: "searchInput.focus()")
    XCTAssertTrue(dropdown.contains("!event.defaultPrevented"))
    XCTAssertTrue(dropdown.contains("!SheetMotion.hasBlockingTopLayerOverlay(above: container)"))
    XCTAssertTrue(try source("SheetView").contains("!overlay.contains(element)"))
  }

  func testLookupPreventsNativeNavigationAndSelection() throws {
    let lookup = try source("LookupView")
    let input = try section(lookup, from: "private func handleInputKeydown", to: "private func handleMenuItemKeydown")
    XCTAssertTrue(try section(input, from: #""ArrowDown""#, to: "moveFocus(").contains("event.preventDefault()"))
    XCTAssertTrue(try section(input, from: #""Enter""#, to: "selectMenuItem(").contains("event.preventDefault()"))
    let options = try section(lookup, from: "private func handleMenuItemKeydown", to: "private func moveFocus")
    let move = try section(options, from: "LookupNavigation(key:", to: "moveFocus(")
    let select = try section(options, from: #""Enter""#, to: "selectMenuItem(")
    XCTAssertTrue(move.contains("event.preventDefault()"))
    XCTAssertTrue(select.contains("event.preventDefault()"))
    XCTAssertTrue(lookup.contains("isDisabled: { isItemDisabled(menuItems[$0]) }"))
    XCTAssertTrue(lookup.contains(#"item.setAttribute("tabindex", "-1")"#))
  }

  func testAccordionCloseKeepsPersistentActionVisible() throws {
    let close = try section(source("AccordionView"), from: "private func beginClose(", to: "private func completeClose(")
    XCTAssertTrue(close.contains(#"!stringEquals(actionButton.dataset["always-visible"]"#))
  }

  func testOutlinerBindsFrozenHandlesAndChecksStateBeforeGrabbing() throws {
    let outliner = try source("OutlinerView")
    let bind = try section(outliner, from: "private func bind(_ item:", to: "self.grab(item)")
    XCTAssertFalse(bind.contains("!isFrozen(item)"))
    XCTAssertTrue(bind.contains("self.canActOn(item)"))
    let grab = try section(outliner, from: "private func grab(", to: "held = item")
    XCTAssertTrue(grab.contains("guard canActOn(item)"))
  }

  func testRepeatHydrationBindsEachListenerOncePerTarget() throws {
    for (view, target, marker) in [
      ("SidebarMenuButtonView", "button", "sidebar-menu-button-hydrated"),
      ("ButtonGroupView", "button", "button-group-bound"),
      ("ColorSchemeButtonGroupView", "button", "color-scheme-button-bound"),
      ("ContrastButtonGroupView", "button", "contrast-button-bound"),
      ("CodeView", "viewer", "code-viewer-bound"),
      ("CodeView", "toggle", "code-toggle-bound"),
    ] {
      let body = try source(view)
      XCTAssertTrue(body.contains("!\(target).hasAttribute(\"data-\(marker)\")"), view)
      XCTAssertTrue(body.contains("\(target).setAttribute(\"data-\(marker)\", \"true\")"), view)
    }
    for view in ["ColorSchemeButtonGroupView", "ContrastButtonGroupView"] {
      let body = try source(view)
      XCTAssertTrue(body.contains("instance.bindButtons()"))
      let listener = try section(body, from: "guard !Self.listening", to: "window.onMediaQueryChange")
      XCTAssertTrue(listener.contains("Self.listening = true"))
    }
    XCTAssertTrue(try source("SidebarMenuButtonView").contains("instance ?? SidebarMenuButtonHydration()"))
  }

  func testDisablingAPickerContainerCoversBoundAndUnboundRoots() throws {
    for view in ["DatePickerView", "TimeInputView", "NumberRangeInputView"] {
      let method = try section(source(view), from: "public static func setDisabled(", to: "\n    }")
      XCTAssertTrue(method.contains("for control in instance.instances where control.isInside(root)"), view)
      XCTAssertTrue(method.contains("setUnhydratedFilterControlsDisabled("), view)
    }
    let state = try source("Support/FilterControlState")
    XCTAssertTrue(state.contains("root.classList.contains(viewClass)"))
    XCTAssertTrue(state.contains(":not([data-hydrated])"))
    XCTAssertTrue(state.contains("root.querySelectorAll(selector)"))
    XCTAssertTrue(state.contains("view.querySelectorAll(controls)"))
  }

  func testPopoverSetsAndReleasesItsInlineAnchor() throws {
    let sheet = try source("DialogSheetView")
    XCTAssertTrue(sheet.contains(#"opener.style.setProperty("anchor-name", names)"#))
    XCTAssertTrue(sheet.contains(#"sheet.style.setProperty("position-anchor", name)"#))
    XCTAssertTrue(sheet.contains(#"sheet.style.removeProperty("position-anchor")"#))
  }

  func testSliderDragAndKeyboardShareComputedDirection() throws {
    let slider = try source("SliderView")
    XCTAssertTrue(slider.contains(#"window.getComputedStyle(slider).getPropertyValue("direction")"#))
    XCTAssertTrue(slider.contains("dragRTL = isRTL(slider)"))
    XCTAssertTrue(slider.contains("let rtl = isRTL(slider)"))
  }

  func testPageChangeReconcilesHistoryAndGenericSubrows() throws {
    let table = try source("TableView")
    let rows = try section(table, from: "private func subrowGroupID(", to: "private func toggleSubrowGroup(")
    for key in ["data-run-id", "data-subrow-id", "data-parent-child-run-id", "data-subrow-parent-id"] {
      XCTAssertTrue(rows.contains(key), key)
    }
    XCTAssertTrue(rows.contains(#"owned(".lemma-history-sub-row, .table-sub-row")"#))
    let paging = try section(table, from: "private func goToPage(", to: "public enum TableFactory")
    XCTAssertTrue(paging.contains("TableView.isSubrowVisible("))
    XCTAssertTrue(paging.contains("expandedParentIDs: expandedSubrowGroups"))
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
    XCTAssertTrue(table.contains(#"owned("input[data-table-row-selection='true'], input[name='row-selection']")"#))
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
    XCTAssertTrue(sheet.contains("document.fullscreenElement"))
    let modalCheck = try section(sheet, from: "private func ownsKeyboard()", to: "private func key(")
    XCTAssertTrue(modalCheck.contains(#"document.querySelectorAll("dialog:modal")"#))
    XCTAssertFalse(modalCheck.contains(#"document.querySelectorAll("dialog[open]")"#))
    XCTAssertTrue(try source("SheetView").contains(#"document.querySelectorAll("dialog:modal")"#))
    XCTAssertTrue(try source("PopoverView").contains(#"document.querySelectorAll("dialog:modal")"#))
    for picker in ["DatePickerView", "TimeInputView"] {
      let trap = try section(source(picker), from: "private func trapTab(", to: "// MARK: - State")
      XCTAssertTrue(trap.contains("TabFocus.stops(in: popover)"), picker)
      XCTAssertTrue(trap.contains("popover.contains(active)"), picker)
      XCTAssertTrue(trap.contains("DOM.FocusOptions(preventScroll: true, focusVisible: true)"), picker)
    }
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
