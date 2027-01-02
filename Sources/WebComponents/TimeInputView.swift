import CSSBuilder
import CSSOMBuilder
import DesignTokens
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import WebTypes

// TimeInputView builds on both sides so TimeInputFactory can draw one on the
// client (the filter bar adds fields there). build() stays embedded-safe:
// stringIsEmpty/stringEquals, `if let` rather than `== nil` on a String?.

/// A field that holds a time of day on a 12-hour clock, as the tables' "at"
/// columns read ("5:40 PM"), picked from three scrolling columns—hour 1–12,
/// minutes, AM/PM—in the date picker's popover, field and footer
/// (DatePickerView), so the two read as one family.
///
/// The field shows the time ("9:30 AM"); a hidden input carries it as `HH:MM`
/// (24-hour) under `name`. A range input (`range: true`) holds a span of the
/// day instead, picked in the reader's clock and carried with the reader's
/// IANA zone (`TimeRangeValue`, `09:00..17:30[Asia/Kolkata]`); one set in
/// another zone reads converted to the reader's clock: Time start and Time
/// end—as a year range's are Year start and Year end (FormDateView)—each its
/// columns, one over the other in one popover, as a date range is one popover.
/// Either end may stay open. The field is read-only and asks for no
/// keyboard: a tap opens the columns, and a tap on an hour or a minute sets
/// it. With the keyboard, Enter, Space or ↓ opens them; ↑ and ↓ move through
/// a column and set as they go, Home and End go to its ends, Tab goes to the
/// next column, Esc closes, Backspace in the field clears it.
public struct TimeInputView: HTMLContent {
  let id: String
  let name: String
  /// `HH:MM`, or for a range `HH:MM..HH:MM[Zone/Name]`; empty for none.
  let value: String
  let placeholder: String
  let range: Bool
  let labelText: String
  /// Accessible name used on the combobox trigger when `label` is empty.
  let ariaLabel: String?
  let fullWidth: Bool
  let disabled: Bool
  let `class`: String
  /// The id of the form it submits with, when it sits outside that form.
  let form: String?

  public init(
    id: String,
    name: String,
    value: String = "",
    placeholder: String = "Select a time",
    range: Bool = false,
    label: String = "",
    ariaLabel: String? = nil,
    fullWidth: Bool = true,
    disabled: Bool = false,
    class: String = "",
    form: String? = nil
  ) {
    self.id = id
    self.name = name
    self.value = value
    self.placeholder = placeholder
    self.range = range
    self.labelText = label
    self.ariaLabel = ariaLabel
    self.fullWidth = fullWidth
    self.disabled = disabled
    self.`class` = `class`
    self.form = form
  }

  /// The value in force, in its own source zone for a range (never dropping an
  /// implicit midnight boundary in a foreign zone), or a single time.
  static func parts(_ value: String, range: Bool) -> (start: TimeOfDay?, end: TimeOfDay?) {
    if range {
      guard let span = TimeRangeValue.parse(value) else { return (nil, nil) }
      return span.editingParts
    }
    return (TimeOfDay.parse(value), nil)
  }

  /// The source IANA zone carried by a range value, or empty for none/single time.
  static func zone(of value: String, range: Bool) -> String {
    guard range else { return "" }
    return TimeRangeValue.parse(value)?.zone ?? ""
  }

  /// The value a form submits for times: a span preserves `zone` when non-empty
  /// (falling back to the reader's zone for fresh selections), a single time as it is.
  static func param(start: TimeOfDay?, end: TimeOfDay?, range: Bool, zone: String = "") -> String {
    guard range else { return start?.text ?? "" }
    if case .none = start, case .none = end { return "" }
    let resolvedZone = stringIsEmpty(zone) ? ViewerZone.name() : zone
    return TimeRangeValue(start: start, end: end, zone: resolvedZone).param
  }

  /// What the field shows for times: includes the explicit source zone suffix
  /// when `zone` differs from the reader's zone.
  static func fieldText(start: TimeOfDay?, end: TimeOfDay?, range: Bool, zone: String = "") -> String {
    guard range else { return start?.text12 ?? "" }
    return TimeRangeValue.words(start, end, zone: zone)
  }

  /// What the field shows for a value as given (`TimeRangeValue.label`).
  static func valueText(_ value: String, range: Bool) -> String {
    guard range else { return TimeOfDay.parse(value)?.text12 ?? "" }
    return TimeRangeValue.parse(value)?.label ?? ""
  }

  public func build() -> DOM.Node {
    let (start, end) = Self.parts(value, range: range)
    let spanZone = Self.zone(of: value, range: range)
    let isForeignZone = range && !stringIsEmpty(spanZone) && !stringEquals(spanZone, ViewerZone.name())
    // The value as given—a span keeps the zone it was set in until reset.
    let param = range ? TimeRangeValue.parse(value)?.param ?? "" : TimeOfDay.parse(value)?.text ?? ""
    let rootClass = stringIsEmpty(`class`)
      ? "time-input-view\(fullWidth ? " time-input-full-width" : "")"
      : "time-input-view\(fullWidth ? " time-input-full-width" : "") \(`class`)"

    var valueInput = input()
      .type(.hidden)
      .name(name)
      .value(param)
      .disabled(disabled)
      .class("time-input-value")
    if let form {
      valueInput = valueInput.form(form)
    }

    var triggerAttributes: [(String, String)] = [
      ("role", "combobox"),
      ("aria-haspopup", "dialog"),
      ("aria-expanded", "false"),
      ("aria-controls", "\(id)-popover"),
    ]
    if stringIsEmpty(labelText) {
      let fallbackName: String
      if let explicit = ariaLabel, !stringIsEmpty(explicit) {
        fallbackName = explicit
      } else if !stringIsEmpty(placeholder) {
        fallbackName = placeholder
      } else {
        fallbackName = range ? "Choose times" : "Choose time"
      }
      triggerAttributes.append(("aria-label", fallbackName))
    }

    let toggleNode = ButtonView(
      icon: IconView(icon: { s in ClockIconView(size: s) }, size: ButtonView.ButtonSize.medium.iconSize),
      weight: .plain,
      size: .medium,
      disabled: disabled,
      ariaLabel: range ? "Choose times" : "Choose time",
      class: "time-input-toggle"
    ).build()
    if let toggleElement = toggleNode as? DOM.Element {
      toggleElement.attributes.append(("tabindex", "-1"))
      toggleElement.attributes.append(("aria-hidden", "true"))
    }

    return div {
      valueInput

      TextInputView(
        id: id,
        name: "",
        placeholder: placeholder,
        value: Self.valueText(value, range: range),
        disabled: disabled,
        readonly: true,
        label: labelText,
        fullWidth: fullWidth,
        class: "time-input-field",
        inputMode: HTML.InputMode.none,
        inputAttributes: triggerAttributes
      )

      toggleNode

      PopoverView(
        id: "\(id)-popover",
        placement: .bottomStart,
        showsArrow: false,
        ariaLabel: range ? "Choose times" : "Choose time",
        managed: true,
        class: "time-input-popover",
        body: {
          div {
            if range {
              let zoneNote = div { isForeignZone ? "Times in \(spanZone)" : "" }
                .class("time-input-zone-note")
                .role(.status)
              if isForeignZone { zoneNote } else { zoneNote.hidden() }
              TimeInputPartView(
                part: "start", caption: "Time start", tooltip: "Start time of the range.", time: start)
              TimeInputPartView(part: "end", caption: "Time end", tooltip: "End time of the range.", time: end)
            } else {
              TimeInputPartView(part: "start", caption: "", tooltip: nil, time: start)
            }
          }
          .class("time-input-parts")
        },
        footer: {
          div {
            ButtonView(
              label: "Reset", icon: IconView(icon: { s in RotateCounterclockwiseIconView(size: s) }, size: ButtonView.ButtonSize.medium.labelIconSize),
              buttonColor: .blue,
              weight: .plain,
              size: .medium,
              class: "time-input-reset",
              labelFontWeight: fontWeightNormal
            )
            ButtonView(
              label: "Done",
              icon: IconView(icon: { s in CheckIconView(size: s) }, size: ButtonView.ButtonSize.medium.labelIconSize),
              buttonColor: .blue,
              weight: .plain,
              size: .medium,
              class: "time-input-done"
            )
          }
          .class("time-input-footer")
        }
      )
    }
    .class(rootClass)
    .data("disabled", disabled)
    .data("range", range)
    .data("zone", spanZone)
    .data("open", false)
    .style {
      selector("&") {
        position(.relative)
        display(.inlineBlock)
        fontFamily(typographyFontSans)
      }
      selector("&.time-input-full-width") { width(perc(100)) }

      // The field is the date picker's: a button in an input's clothes, a
      // text input's inset and height, no caret, the base background, room
      // at the end for the clock, as a text input's end icon has.
      descendant(".time-input-field .text-input-input") {
        paddingInlineEnd(calc(spacing12 + lineHeightSmall22 + spacing8)).important()
        backgroundColor(backgroundColorBase).important()
        cursor(.pointer).important()
        userSelect(.none)
        fontVariantNumeric(.tabularNums)
      }
      descendant(".time-input-field.text-input-disabled .text-input-input") {
        backgroundColor(backgroundColorDisabled).important()
        cursor(cursorNotAllowed).important()
      }
      descendant(".time-input-field .text-input-input:focus") {
        borderColor(borderColorBlue).important()
        outline(borderWidthBase, .solid, borderColorBlueFocus).important()
        outlineOffset(px(0)).important()
      }
      selector("&[data-open='true'] .time-input-field .text-input-input") {
        borderColor(borderColorBlue).important()
        outline(borderWidthBase, .solid, borderColorBlueFocus).important()
        outlineOffset(px(0)).important()
      }
      descendant(".time-input-toggle") {
        position(.absolute)
        // Centered in the field's 48: (48 − 32) / 2; its 16 icon 12 inside
        // the border, as a text input's end icon.
        insetBlockEnd(spacing8)
        insetInlineEnd(calc(borderWidthBase + spacing4))
        width(size32).important()
        height(size32).important()
        minWidth(size32).important()
        minHeight(size32).important()
        padding(0).important()
        backgroundColor(backgroundColorTransparent).important()
        borderColor(borderColorTransparent).important()
      }
      // The field is 40 on a phone (`ButtonView.phoneStepFieldCSS`): the
      // button's 32 stay centered, (40 − 32) / 2.
      media(maxWidth(maxWidthBreakpointPhoneNarrow)) {
        selector("\(ButtonView.phoneStep) & .time-input-toggle") { insetBlockEnd(spacing4).important() }
      }

      // Exactly the field's width, as the date picker's calendar is (user,
      // 2026-10-10); border only. Its columns share the width.
      descendant(".time-input-popover") {
        minWidth(0).important()
        maxWidth(.none).important()
        boxShadow(.none).important()
        boxSizing(.borderBox)
      }
      descendant(".time-input-popover:not([data-popover-anchored='true'])") {
        insetInlineStart(0).important()
        insetInlineEnd(0).important()
        width(perc(100)).important()
      }
      // Time start over Time end, one a row as every form has it (user,
      // 2026-10-10), so the popover is one end's width.
      selector("&[data-range='true'] .time-input-parts") {
        flexDirection(.column)
      }
      descendant(".time-input-popover:not([data-popover-anchored='true'])[data-placement^='bottom']") {
        top(calc("100% + \(spacing4.value)"))
      }
      descendant(".time-input-popover:not([data-popover-anchored='true'])[data-placement^='top']") {
        bottom(calc("100% + \(spacing4.value)"))
      }
      descendant(".time-input-popover .popover-body") {
        padding(spacing8).important()
        overflowY(.auto)
        CSS.Property("overscroll-behavior", "contain")
      }
      descendant(".time-input-popover .popover-footer") {
        padding(spacing8).important()
      }
      descendant(".time-input-parts") {
        display(.flex)
        gap(spacing16)
      }
      descendant(".time-input-zone-note") {
        fontSize(fontSizeMedium16)
        lineHeight(lineHeightSmall22)
        color(colorSubtle)
        margin(0)
      }
      descendant(".time-input-footer") {
        display(.flex)
        flex(1)
        justifyContent(.spaceBetween)
        alignItems(.center)
        gap(spacing8)
      }
    }
  }
}

#if CLIENT
  import WebAPIs

  private final class TimeInputInstance: @unchecked Sendable {
    private let root: DOM.Element
    private let valueInput: HTML.HTMLInputElement?
    private let field: HTML.HTMLInputElement?
    private let toggle: DOM.Element?
    private let popover: DOM.Element?
    private let resetButton: DOM.Element?
    private let doneButton: DOM.Element?
    private let zoneNote: DOM.Element?
    private let isRange: Bool
    private var start: TimeOfDay?
    private var end: TimeOfDay?
    /// Source IANA zone preserved while editing a recurring foreign-zone range.
    private var zone: String = ""
    private var isOpen = false
    private var revealingProgrammatically = false
    private let anchoredPopover: AnchoredPopover?

    init(root: DOM.Element) {
      self.root = root
      self.lifecycle = FilterControlLifecycle(initiallyConnected: root.isConnected)
      valueInput = root.querySelector(".time-input-value") as? HTML.HTMLInputElement
      field = root.querySelector(".time-input-field .text-input-input") as? HTML.HTMLInputElement
      toggle = root.querySelector(".time-input-toggle")
      popover = root.querySelector(".time-input-popover")
      resetButton = root.querySelector(".time-input-reset")
      doneButton = root.querySelector(".time-input-done")
      zoneNote = root.querySelector(".time-input-zone-note")
      isRange = stringEquals(root.getAttribute(data("range")) ?? "", "true")
      if let popover {
        anchoredPopover = AnchoredPopover(
          popover: popover,
          preferredPlacement: .bottomStart,
          renderInPlace: stringEquals(popover.getAttribute(data("render-in-place")) ?? "", "true"),
          matchAnchorWidth: true,
          gap: 4.0,
          margin: 8.0,
          portalScopeClasses: ["time-input-view"],
          portalScopeData: [(data("range"), isRange ? "true" : "false")]
        )
      } else {
        anchoredPopover = nil
      }
      let initialRaw = valueInput?.value ?? ""
      let parts = TimeInputView.parts(initialRaw, range: isRange)
      start = parts.start
      end = parts.end
      zone = TimeInputView.zone(of: initialRaw, range: isRange)
      // Preserve foreign-zone wall-clock display and explicit source zone.
      field?.value = TimeInputView.valueText(initialRaw, range: isRange)
      syncZoneNote()
      syncDisabled()

      root.setAttribute(data("hydrated"), true)
      if let field {
        field.setAttribute("role", "combobox")
        field.setAttribute("aria-haspopup", "dialog")
        field.setAttribute("aria-expanded", "false")
        if let popover, let popoverID = popover.getAttribute("id") {
          field.setAttribute("aria-controls", popoverID)
        }
      }
      // The field is the keyboard's way in; the clock is the pointer's.
      toggle?.setAttribute("tabindex", "-1")
      toggle?.setAttribute("aria-hidden", "true")
      bindEvents()
    }

    // MARK: - Events

    private func bindEvents() {
      if let field {
        _ = field.addEventListener(.click) { [self] _ in
          if self.isOpen { self.close(returnFocus: false) } else { self.open(fromKeyboard: false) }
        }
        _ = field.addEventListener(.keydown) { [self] event in
          if self.isControlDisabled() { return }
          let key = event.key
          if stringEquals(key, "Enter") || stringEquals(key, " ") || stringEquals(key, "ArrowDown") {
            event.preventDefault()
            self.open(fromKeyboard: true)
          } else if stringEquals(key, "Backspace") || stringEquals(key, "Delete") {
            event.preventDefault()
            self.start = nil
            self.end = nil
            self.zone = ""
            self.commit()
          }
        }
      }
      if let toggle {
        _ = toggle.addEventListener(.click) { [self] _ in
          if self.isControlDisabled() { return }
          if self.isOpen { self.close(returnFocus: true) } else { self.open(fromKeyboard: false) }
        }
      }
      if let resetButton {
        _ = resetButton.addEventListener(.click) { [self] _ in
          if self.isControlDisabled() { return }
          self.start = nil
          self.end = nil
          self.zone = ""
          self.commit()
          self.markAll()
        }
      }
      if let doneButton {
        _ = doneButton.addEventListener(.click) { [self] _ in self.close(returnFocus: true) }
      }
      for column in root.querySelectorAll(".time-input-column") {
        _ = column.addEventListener(.click) { [self] event in
          guard let target = event.target, let option = target.closest(".time-input-option") else { return }
          self.pick(option, in: column, fromKeyboard: false)
        }
        _ = column.addEventListener(.keydown) { [self] event in
          self.handleColumnKey(event, column: column)
        }
      }
      if let popover {
        _ = popover.addEventListener(.keydown) { [self] event in
          let key = event.key
          if stringEquals(key, "Escape") {
            event.preventDefault()
            event.stopPropagation()
            self.close(returnFocus: true)
          } else if stringEquals(key, "Tab") {
            self.trapTab(event)
          }
        }
        _ = popover.addEventListener("focusin") { [self] event in
          guard self.isOpen, !self.revealingProgrammatically, let target = event.target else { return }
          ScrollPort.revealManagedSurface(
            surface: popover,
            scrollable: target.closest(".time-input-column"),
            focusTarget: target
          )
        }
      }
      // A tap or click anywhere else closes it, as the date picker's does.
      Self.listen()
    }

    private nonisolated(unsafe) static var opened: [TimeInputInstance] = []
    private nonisolated(unsafe) static var listening = false
    private nonisolated(unsafe) static var made = 0
    private lazy var number: Int = {
      Self.made += 1
      return Self.made
    }()

    private var lifecycle: FilterControlLifecycle
    fileprivate var isConnected: Bool { root.isConnected }

    fileprivate func isControlDisabled() -> Bool {
      stringEquals(root.getAttribute(data("disabled")) ?? "", "true") || (field?.hasAttribute("disabled") ?? false)
    }

    fileprivate func syncDisabled() {
      let disabled = isControlDisabled()
      if disabled {
        valueInput?.setAttribute("disabled", "")
      } else {
        valueInput?.removeAttribute("disabled")
      }
    }

    fileprivate func setDisabled(_ disabled: Bool) {
      root.setAttribute(data("disabled"), disabled)
      if disabled {
        field?.setAttribute("disabled", "")
        toggle?.setAttribute("disabled", "")
        valueInput?.setAttribute("disabled", "")
        close(returnFocus: false)
      } else {
        field?.removeAttribute("disabled")
        toggle?.removeAttribute("disabled")
        valueInput?.removeAttribute("disabled")
      }
    }

    fileprivate func shouldPrune() -> Bool {
      lifecycle.shouldPrune(isConnected: isConnected)
    }

    fileprivate func isInside(_ target: DOM.Element) -> Bool {
      root.id == target.id || target.contains(root)
    }

    fileprivate func shouldDispose(in target: DOM.Element) -> Bool {
      lifecycle.shouldDispose(targetMatches: isInside(target), isConnected: isConnected)
    }

    fileprivate func dispose() {
      guard lifecycle.markDisposed() else { return }
      close(returnFocus: false)
      Self.opened.removeAll { $0.number == number }
      root.removeAttribute(data("hydrated"))
    }

    private static func listen() {
      guard !listening else { return }
      listening = true
      _ = document.addEventListener(.mousedown) { event in
        guard let target = event.target else { return }
        for input in opened where input.isOpen {
          if !input.root.contains(target) && !(input.popover?.contains(target) ?? false) {
            input.close(returnFocus: false)
          }
        }
      }
    }

    fileprivate static func pruneDisconnected() {
      var kept: [TimeInputInstance] = []
      kept.reserveCapacity(opened.count)
      for input in opened {
        if input.shouldPrune() {
          input.dispose()
        } else {
          kept.append(input)
        }
      }
      opened = kept
    }

    fileprivate static func disposeOpened(in target: DOM.Element) {
      var kept: [TimeInputInstance] = []
      kept.reserveCapacity(opened.count)
      for input in opened {
        if input.shouldDispose(in: target) {
          input.dispose()
        } else {
          kept.append(input)
        }
      }
      opened = kept
    }

    private func handleColumnKey(_ event: Event, column: DOM.Element) {
      let key = event.key
      let options = column.querySelectorAll(".time-input-option")
      guard !options.isEmpty else { return }
      var index = 0
      for (position, option) in options.enumerated() {
        if let tabindex = option.getAttribute("tabindex"), stringEquals(tabindex, "0") { index = position }
      }
      var target: Int?
      if stringEquals(key, "ArrowUp") {
        target = index > 0 ? index - 1 : options.count - 1
      } else if stringEquals(key, "ArrowDown") {
        target = index < options.count - 1 ? index + 1 : 0
      } else if stringEquals(key, "Home") {
        target = 0
      } else if stringEquals(key, "End") {
        target = options.count - 1
      } else if stringEquals(key, "Enter") || stringEquals(key, " ") {
        event.preventDefault()
        pick(options[index], in: column, fromKeyboard: true)
        return
      }
      guard let target else { return }
      event.preventDefault()
      // A time scroller sets as it moves, as the platforms' own do.
      pick(options[target], in: column, fromKeyboard: true)
    }

    /// Tab stays in the popover while it is open, coming round at either end.
    private func trapTab(_ event: Event) {
      guard let popover else { return }
      let focusable = TabFocus.stops(in: popover)
      guard !focusable.isEmpty else {
        event.preventDefault()
        return
      }
      let first = focusable[0]
      let last = focusable[focusable.count - 1]
      guard let active = document.activeElement, popover.contains(active), active.id != popover.id else {
        event.preventDefault()
        (event.shiftKey ? last : first).focus(DOM.FocusOptions(preventScroll: true, focusVisible: true))
        return
      }
      if event.shiftKey {
        if active.id == first.id {
          event.preventDefault()
          last.focus(DOM.FocusOptions(preventScroll: true, focusVisible: true))
        }
      } else if active.id == last.id {
        event.preventDefault()
        first.focus(DOM.FocusOptions(preventScroll: true, focusVisible: true))
      }
    }

    // MARK: - State

    /// Sets the hour or minute an option names, in its part; a part first
    /// given its hour starts at :00, first given its minute at 00:.
    private func pick(_ option: DOM.Element, in column: DOM.Element, fromKeyboard: Bool) {
      guard let raw = option.getAttribute(data("value")), let value = parseInt(raw),
        let unit = column.getAttribute(data("unit")),
        let part = column.closest(".time-input-part-view")?.getAttribute(data("part"))
      else { return }
      let isEnd = stringEquals(part, "end")
      let current = isEnd ? end : start
      // A part first given its hour starts at :00 AM; first given its
      // minutes or its half of the day, at 12.
      let hour12 = stringEquals(unit, "hour") ? value : current?.hour12 ?? 12
      let minute = stringEquals(unit, "minute") ? value : current?.minute ?? 0
      let pm = stringEquals(unit, "period") ? value == 1 : current?.isPM ?? false
      let time = TimeOfDay(hour12: hour12, minute: minute, pm: pm)
      if isEnd { end = time } else { start = time }
      commit()
      markAll()
      revealingProgrammatically = true
      option.focus(DOM.FocusOptions(preventScroll: true, focusVisible: fromKeyboard))
      revealingProgrammatically = false
      if let popover {
        ScrollPort.revealManagedSurface(surface: popover, scrollable: column, focusTarget: option)
      } else {
        ScrollPort.reveal(option, in: column)
      }
    }

    /// The value and the field, from the times in force, preserving any foreign
    /// source zone until the range is explicitly cleared.
    private func commit() {
      if case .none = start, case .none = end {
        zone = ""
      }
      let activeZone = isRange ? (stringIsEmpty(zone) ? ViewerZone.name() : zone) : ""
      let hasValue = start != nil || end != nil
      root.setAttribute(data("zone"), hasValue ? activeZone : "")
      syncZoneNote()
      valueInput?.value = TimeInputView.param(start: start, end: end, range: isRange, zone: activeZone)
      field?.value = TimeInputView.fieldText(start: start, end: end, range: isRange, zone: activeZone)
      valueInput?.dispatchEvent(.input)
      valueInput?.dispatchEvent(.change)
    }

    private func syncZoneNote() {
      guard isRange, let zoneNote else { return }
      let hasValue = start != nil || end != nil
      let isForeign = hasValue && !stringIsEmpty(zone) && !stringEquals(zone, ViewerZone.name())
      if isForeign {
        zoneNote.textContent = stringJoin(["Times in ", zone], separator: "")
        zoneNote.removeAttribute("hidden")
      } else {
        zoneNote.textContent = ""
        zoneNote.setAttribute("hidden", "")
      }
    }

    /// Each column's selected option, and its Tab stop.
    private func markAll() {
      for column in (popover ?? root).querySelectorAll(".time-input-column") {
        guard let unit = column.getAttribute(data("unit")),
          let part = column.closest(".time-input-part-view")?.getAttribute(data("part"))
        else { continue }
        let time = stringEquals(part, "end") ? end : start
        let selected: Int? = time.map { time in
          stringEquals(unit, "hour") ? time.hour12 : stringEquals(unit, "minute") ? time.minute : time.isPM ? 1 : 0
        }
        let options = column.querySelectorAll(".time-input-option")
        var focus = 0
        for (index, option) in options.enumerated() {
          let value = parseInt(option.getAttribute(data("value")) ?? "")
          let isSelected = selected.map { selected in value.map { $0 == selected } ?? false } ?? false
          if isSelected { focus = index }
          option.setAttribute("aria-selected", isSelected ? "true" : "false")
        }
        for (index, option) in options.enumerated() {
          option.setAttribute("tabindex", index == focus ? "0" : "-1")
        }
      }
    }

    private func open(fromKeyboard: Bool) {
      guard let popover else { return }
      syncDisabled()
      if isControlDisabled() { return }
      lifecycle.noteConnected(isConnected)
      syncZoneNote()
      markAll()
      isOpen = true
      if !Self.opened.contains(where: { $0.number == number }) { Self.opened.append(self) }
      popover.setAttribute(data("open"), true)
      root.setAttribute(data("open"), true)
      field?.setAttribute("aria-expanded", "true")
      position()
      // Each column brought round to its time without scrolling outer clipped ancestors.
      let columns = (self.popover ?? root).querySelectorAll(".time-input-column")
      for column in columns {
        if let selectedOption = column.querySelector("[tabindex=\"0\"]") {
          ScrollPort.reveal(selectedOption, in: column)
        }
      }
      let firstColumn = columns.first
      let focusOption = firstColumn?.querySelector("[tabindex=\"0\"]")
      revealingProgrammatically = true
      focusOption?.focus(DOM.FocusOptions(preventScroll: true, focusVisible: fromKeyboard))
      revealingProgrammatically = false
      ScrollPort.revealManagedSurface(surface: popover, scrollable: firstColumn, focusTarget: focusOption)
    }

    private func close(returnFocus: Bool) {
      guard isOpen else { return }
      isOpen = false
      Self.opened.removeAll { $0.number == number }
      let columns = (popover ?? root).querySelectorAll(".time-input-column")
      anchoredPopover?.unmount()
      popover?.setAttribute(data("open"), false)
      root.setAttribute(data("open"), false)
      field?.setAttribute("aria-expanded", "false")
      popover?.style.setProperty("translate", "")
      for column in columns {
        ScrollPort.resetManagedSurface(scrollable: column)
      }
      if returnFocus {
        field?.focus(DOM.FocusOptions(preventScroll: true))
      }
    }

    // MARK: - Placement

    /// Anchors the time picker popover in the top layer (with portal fallback),
    /// flipping above the field and clamping to the viewport whenever needed.
    private func position() {
      guard let anchoredPopover else { return }
      let anchorElement: DOM.Element = field ?? root
      anchoredPopover.mount(anchoredTo: anchorElement)
    }
  }

  public class TimeInputHydration: @unchecked Sendable {
    public static nonisolated(unsafe) var instance: TimeInputHydration?
    private var instances: [TimeInputInstance] = []

    public init() {
      for root in document.querySelectorAll(".time-input-view") {
        hydrate(element: root)
      }
    }

    private func pruneDisconnectedInstances() {
      var kept: [TimeInputInstance] = []
      kept.reserveCapacity(instances.count)
      for input in instances {
        if input.shouldPrune() {
          input.dispose()
        } else {
          kept.append(input)
        }
      }
      instances = kept
      TimeInputInstance.pruneDisconnected()
    }

    public static func hydrateIfPresent() {
      instance?.pruneDisconnectedInstances()
      guard document.querySelector(".time-input-view") != nil else { return }
      if let instance {
        for root in document.querySelectorAll(".time-input-view") {
          instance.hydrate(element: root)
        }
      } else {
        instance = TimeInputHydration()
      }
    }

    private init(binding: Bool) {}

    public static func shared() -> TimeInputHydration {
      if let instance { return instance }
      let created = TimeInputHydration(binding: false)
      instance = created
      return created
    }

    /// Binds one input; one already bound is left as it is.
    public func hydrate(element: DOM.Element) {
      if let _ = element.getAttribute(data("hydrated")) { return }
      pruneDisconnectedInstances()
      instances.append(TimeInputInstance(root: element))
    }

    /// Synchronizes disabled state across visible controls and the named hidden value input.
    public static func setDisabled(_ disabled: Bool, in root: DOM.Element) {
      if let instance {
        for control in instance.instances where control.isInside(root) {
          control.setDisabled(disabled)
        }
      }
      setUnhydratedFilterControlsDisabled(
        disabled, in: root, viewClass: "time-input-view",
        controls: ".time-input-value, .time-input-field .text-input-input, .time-input-toggle")
    }

    /// Disposes any time input instances at or inside `root` (and prunes already
    /// disconnected instances) before `root` is removed from the DOM.
    public static func dispose(in root: DOM.Element) {
      if let hydration = instance {
        var kept: [TimeInputInstance] = []
        kept.reserveCapacity(hydration.instances.count)
        for input in hydration.instances {
          if input.shouldDispose(in: root) {
            input.dispose()
          } else {
            kept.append(input)
          }
        }
        hydration.instances = kept
      }
      TimeInputInstance.disposeOpened(in: root)
    }
  }

  public enum TimeInputFactory {
    public static func createElement(
      id: String,
      name: String,
      value: String = "",
      placeholder: String = "Select a time",
      range: Bool = false,
      ariaLabel: String? = nil,
      fullWidth: Bool = true,
      class: String = "",
      hydrator: TimeInputHydration? = nil
    ) -> DOM.Element {
      let view = TimeInputView(
        id: id,
        name: name,
        value: value,
        placeholder: placeholder,
        range: range,
        ariaLabel: ariaLabel,
        fullWidth: fullWidth,
        class: `class`
      )
      let element = renderDetachedElement(view.render())
      hydrator?.hydrate(element: element)
      return element
    }
  }
#endif
