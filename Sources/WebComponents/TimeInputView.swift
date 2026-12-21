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
  /// `HH:MM`, or `HH:MM:SS` with `showsSeconds`; for a range `HH:MM..HH:MM[Zone/Name]`; empty for none.
  let value: String
  let placeholder: String
  let range: Bool
  let showsSeconds: Bool
  let labelText: String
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
    showsSeconds: Bool = false,
    label: String = "",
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
    self.showsSeconds = showsSeconds
    self.labelText = label
    self.fullWidth = fullWidth
    self.disabled = disabled
    self.`class` = `class`
    self.form = form
  }

  /// The value in force, in the reader's clock: one time, or a span.
  static func parts(_ value: String, range: Bool, showsSeconds: Bool = false) -> (start: TimeOfDay?, end: TimeOfDay?) {
    if range {
      guard let span = TimeRangeValue.parse(value) else { return (nil, nil) }
      return span.local
    }
    return (showsSeconds ? TimeOfDay.parseWithSeconds(value) : TimeOfDay.parse(value), nil)
  }

  /// The value a form submits for times in the reader's clock: a span
  /// with the reader's zone, a single time as it is.
  static func param(start: TimeOfDay?, end: TimeOfDay?, range: Bool, showsSeconds: Bool = false) -> String {
    guard range else {
      guard let start else { return "" }
      return showsSeconds ? start.textWithSeconds : start.text
    }
    if case .none = start, case .none = end { return "" }
    return TimeRangeValue.fromLocal(start: start, end: end).param
  }

  /// What the field shows for times picked in the reader's clock: "9:00
  /// AM–5:30 PM", "Since 9:00 AM", "9:30 AM", or "9:30:15 AM".
  static func fieldText(start: TimeOfDay?, end: TimeOfDay?, range: Bool, showsSeconds: Bool = false) -> String {
    guard range else {
      guard let start else { return "" }
      return showsSeconds ? start.text12WithSeconds : start.text12
    }
    return TimeRangeValue.words(start, end)
  }

  /// What the field shows for a value as given, on the reader's clock
  /// (TimeRangeValue.label).
  static func valueText(_ value: String, range: Bool, showsSeconds: Bool = false) -> String {
    guard range else {
      guard let parsed = showsSeconds ? TimeOfDay.parseWithSeconds(value) : TimeOfDay.parse(value) else { return "" }
      return showsSeconds ? parsed.text12WithSeconds : parsed.text12
    }
    return TimeRangeValue.parse(value)?.label ?? ""
  }

  public func build() -> DOM.Node {
    let (start, end) = Self.parts(value, range: range, showsSeconds: showsSeconds)
    // The value as given—a span keeps the zone it was set in until the
    // reader picks anew.
    let param: String
    if range {
      param = TimeRangeValue.parse(value)?.param ?? ""
    } else if let start {
      param = showsSeconds ? start.textWithSeconds : start.text
    } else {
      param = ""
    }
    let rootClass = stringIsEmpty(`class`)
      ? "time-input-view\(fullWidth ? " time-input-full-width" : "")"
      : "time-input-view\(fullWidth ? " time-input-full-width" : "") \(`class`)"

    var valueInput = input()
      .type(.hidden)
      .name(name)
      .value(param)
      .class("time-input-value")
    if let form {
      valueInput = valueInput.form(form)
    }

    return div {
      valueInput

      TextInputView(
        id: id,
        name: "",
        placeholder: placeholder,
        value: Self.valueText(value, range: range, showsSeconds: showsSeconds),
        disabled: disabled,
        readonly: true,
        label: labelText,
        fullWidth: fullWidth,
        class: "time-input-field",
        inputMode: HTML.InputMode.none
      )

      ButtonView(
        icon: IconView(icon: { s in ClockIconView(size: s) }, size: ButtonView.ButtonSize.medium.iconSize),
        weight: .plain,
        size: .medium,
        disabled: disabled,
        ariaLabel: range ? "Choose times" : "Choose time",
        class: "time-input-toggle"
      )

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
              TimeInputPartView(
                part: "start", caption: "Time start", tooltip: "Start time of the range.", time: start)
              TimeInputPartView(part: "end", caption: "Time end", tooltip: "End time of the range.", time: end)
            } else {
              TimeInputPartView(part: "start", caption: "", tooltip: nil, time: start, showsSeconds: showsSeconds)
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
    .data("range", range)
    .data("seconds", showsSeconds)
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
        insetInlineStart(0).important()
        insetInlineEnd(0).important()
        width(perc(100)).important()
        minWidth(0).important()
        maxWidth(.none).important()
        boxShadow(.none).important()
        boxSizing(.borderBox)
      }
      // Time start over Time end, one a row as every form has it (user,
      // 2026-10-10), so the popover is one end's width.
      selector("&[data-range='true'] .time-input-parts") {
        flexDirection(.column)
      }
      descendant(".time-input-popover[data-placement^='bottom']") {
        top(calc("100% + \(spacing4.value)"))
      }
      descendant(".time-input-popover[data-placement^='top']") {
        bottom(calc("100% + \(spacing4.value)"))
      }
      descendant(".time-input-popover .popover-body") {
        padding(spacing8).important()
      }
      descendant(".time-input-popover .popover-footer") {
        padding(spacing8).important()
      }
      descendant(".time-input-parts") {
        display(.flex)
        gap(spacing16)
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
    private let isRange: Bool
    private let showsSeconds: Bool
    private var start: TimeOfDay?
    private var end: TimeOfDay?
    private var isOpen = false

    init(root: DOM.Element) {
      self.root = root
      valueInput = root.querySelector(".time-input-value") as? HTML.HTMLInputElement
      field = root.querySelector(".time-input-field .text-input-input") as? HTML.HTMLInputElement
      toggle = root.querySelector(".time-input-toggle")
      popover = root.querySelector(".time-input-popover")
      resetButton = root.querySelector(".time-input-reset")
      doneButton = root.querySelector(".time-input-done")
      isRange = stringEquals(root.getAttribute(data("range")) ?? "", "true")
      showsSeconds = stringEquals(root.getAttribute(data("seconds")) ?? "", "true")
      let parts = TimeInputView.parts(valueInput?.value ?? "", range: isRange, showsSeconds: showsSeconds)
      start = parts.start
      end = parts.end
      // The server drew the times in the zone the request named; the
      // browser's is the reader's own, so they are shown again in it.
      field?.value = TimeInputView.valueText(valueInput?.value ?? "", range: isRange, showsSeconds: showsSeconds)

      root.setAttribute(data("hydrated"), true)
      if let field {
        field.setAttribute("aria-haspopup", "dialog")
        field.setAttribute("aria-expanded", "false")
        if let popover, let popoverID = popover.getAttribute("id") {
          field.setAttribute("aria-controls", popoverID)
        }
      }
      // The field is the keyboard's way in; the clock is the pointer's.
      toggle?.setAttribute("tabindex", "-1")
      bindEvents()
    }

    // MARK: - Events

    private func bindEvents() {
      if let field {
        _ = field.addEventListener(.click) { [self] _ in
          if self.isOpen { self.close(returnFocus: false) } else { self.open(fromKeyboard: false) }
        }
        _ = field.addEventListener(.keydown) { [self] event in
          let key = event.key
          if stringEquals(key, "Enter") || stringEquals(key, " ") || stringEquals(key, "ArrowDown") {
            event.preventDefault()
            self.open(fromKeyboard: true)
          } else if stringEquals(key, "Backspace") || stringEquals(key, "Delete") {
            event.preventDefault()
            self.start = nil
            self.end = nil
            self.commit()
          }
        }
      }
      if let toggle {
        _ = toggle.addEventListener(.click) { [self] _ in
          if self.isOpen { self.close(returnFocus: true) } else { self.open(fromKeyboard: false) }
        }
      }
      if let resetButton {
        _ = resetButton.addEventListener(.click) { [self] _ in
          self.start = nil
          self.end = nil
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

    private var everConnected: Bool = false
    fileprivate var isConnected: Bool { root.isConnected }

    fileprivate func shouldPrune() -> Bool {
      if isConnected {
        everConnected = true
        return false
      }
      return everConnected
    }

    private static func listen() {
      guard !listening else { return }
      listening = true
      _ = document.addEventListener(.mousedown) { event in
        guard let target = event.target else { return }
        for input in opened where input.isOpen {
          if !input.root.contains(target) {
            input.close(returnFocus: false)
          }
        }
      }
    }

    fileprivate static func pruneDisconnected() {
      opened.removeAll { $0.shouldPrune() }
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
      let focusable = popover.querySelectorAll(
        "button:not([disabled]), [tabindex]:not([tabindex=\"-1\"])")
      guard !focusable.isEmpty, let active = document.activeElement else { return }
      let first = focusable[0]
      let last = focusable[focusable.count - 1]
      if event.shiftKey {
        if active.id == first.id {
          event.preventDefault()
          last.focus()
        }
      } else if active.id == last.id {
        event.preventDefault()
        first.focus()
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
      // minutes, seconds or its half of the day, at 12.
      let hour12 = stringEquals(unit, "hour") ? value : current?.hour12 ?? 12
      let minute = stringEquals(unit, "minute") ? value : current?.minute ?? 0
      let second = stringEquals(unit, "second") ? value : current?.second ?? 0
      let pm = stringEquals(unit, "period") ? value == 1 : current?.isPM ?? false
      let time = TimeOfDay(hour12: hour12, minute: minute, second: second, pm: pm)
      if isEnd { end = time } else { start = time }
      commit()
      markAll()
      option.focus(DOM.FocusOptions(preventScroll: true, focusVisible: fromKeyboard))
      option.scrollIntoView(CSSOM.ScrollIntoViewOptions(block: .nearest))
    }

    /// The value and the field, from the times in force.
    private func commit() {
      valueInput?.value = TimeInputView.param(start: start, end: end, range: isRange, showsSeconds: showsSeconds)
      field?.value = TimeInputView.fieldText(start: start, end: end, range: isRange, showsSeconds: showsSeconds)
      valueInput?.dispatchEvent(.input)
      valueInput?.dispatchEvent(.change)
    }

    /// Each column's selected option, and its Tab stop.
    private func markAll() {
      for column in root.querySelectorAll(".time-input-column") {
        guard let unit = column.getAttribute(data("unit")),
          let part = column.closest(".time-input-part-view")?.getAttribute(data("part"))
        else { continue }
        let time = stringEquals(part, "end") ? end : start
        let selected: Int? = time.map { time in
          if stringEquals(unit, "hour") { return time.hour12 }
          if stringEquals(unit, "minute") { return time.minute }
          if stringEquals(unit, "second") { return time.second }
          return time.isPM ? 1 : 0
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
      if let _ = field?.getAttribute("disabled") { return }
      markAll()
      isOpen = true
      if !Self.opened.contains(where: { $0.number == number }) { Self.opened.append(self) }
      popover.setAttribute(data("open"), true)
      root.setAttribute(data("open"), true)
      field?.setAttribute("aria-expanded", "true")
      position()
      // Each column brought round to its time.
      for column in root.querySelectorAll(".time-input-column") {
        column.querySelector("[tabindex=\"0\"]")?.scrollIntoView(CSSOM.ScrollIntoViewOptions(block: .nearest))
      }
      root.querySelector(".time-input-column [tabindex=\"0\"]")?
        .focus(DOM.FocusOptions(preventScroll: true, focusVisible: fromKeyboard))
    }

    private func close(returnFocus: Bool) {
      guard isOpen else { return }
      isOpen = false
      Self.opened.removeAll { $0.number == number }
      popover?.setAttribute(data("open"), false)
      root.setAttribute(data("open"), false)
      field?.setAttribute("aria-expanded", "false")
      popover?.style.setProperty("translate", "")
      if returnFocus {
        field?.focus(DOM.FocusOptions(preventScroll: true))
      }
    }

    // MARK: - Placement

    /// Always under the field, as a dropdown opens, and exactly its width
    /// (user, 2026-10-10): the page scrolls on to whatever does not fit.
    private func position() {
      guard let popover else { return }
      popover.setAttribute(data("placement"), "bottom-start")
      popover.style.setProperty("translate", "")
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

    public static func hydrateIfPresent() {
      guard document.querySelector(".time-input-view") != nil else { return }
      if let instance {
        instance.instances.removeAll { $0.shouldPrune() }
        TimeInputInstance.pruneDisconnected()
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
      instances.removeAll { $0.shouldPrune() }
      TimeInputInstance.pruneDisconnected()
      instances.append(TimeInputInstance(root: element))
    }
  }

  public enum TimeInputFactory {
    public static func createElement(
      id: String,
      name: String,
      value: String = "",
      placeholder: String = "Select a time",
      range: Bool = false,
      showsSeconds: Bool = false,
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
        showsSeconds: showsSeconds,
        fullWidth: fullWidth,
        class: `class`
      )
      let element = renderDetachedElement(view.render())
      hydrator?.hydrate(element: element)
      return element
    }
  }
#endif
