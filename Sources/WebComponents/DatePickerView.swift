import CSSBuilder
import CSSOMBuilder
import DesignTokens
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import WebTypes

// DatePickerView builds on both sides so DatePickerFactory can draw one on the
// client (the filter bar adds fields there). build() stays embedded-safe:
// stringIsEmpty/stringEquals, `if let` rather than `== nil` on a String?.

/// A field that holds a day, picked from Gnorium's own calendar rather than
/// the browser's: one popover on every device and pointer, styled like the
/// rest of the page, where the native pickers differ by platform and cannot
/// be restyled.
///
/// The field shows the day in words ("Sep 25, 2026"); a hidden input carries
/// it as `yyyy-mm-dd` under `name`, which is what the form submits. The field
/// is read-only and asks for no keyboard: tapping it opens the calendar.
///
/// A range picker (`range: true`) holds a range of the reader's days instead
/// (`DateRangeValue`): presets on the left—Today, Last 7, 30 and 90 days—
/// and the calendar on the right, as Google Analytics, Stripe, Grafana and
/// Datadog lay theirs out. A preset selects its days in the calendar and
/// stays relative in the value (`-7d..`); two days picked in the calendar
/// make a fixed range—the UTC instants that bound those local days
/// (`2026-09-30T18:30Z..2026-10-08T18:30Z`, Oct 1–8 in India)—the first alone
/// an open one. The field shows it in words ("Oct 1–8, 2026",
/// "Last 7 days"). On a phone the presets sit above the calendar.
public struct DatePickerView: HTMLContent {
  let id: String
  let name: String
  /// `yyyy-mm-dd`, or empty for no day.
  let value: String
  let placeholder: String
  /// Earliest and latest days that can be picked, `yyyy-mm-dd`.
  let min: String?
  let max: String?
  let weekStart: Weekday
  let labelText: String
  /// Accessible name used on the combobox trigger when `label` is empty.
  let ariaLabel: String?
  let fullWidth: Bool
  let disabled: Bool
  let `class`: String
  /// The id of the form it submits with, when it sits outside that form.
  let form: String?
  /// Whether it holds a range of days rather than one.
  let range: Bool
  /// A range picker's presets, each a relative `DateRangeValue`.
  let presets: [(value: String, label: String)]

  /// The day a week starts on, the calendar's first column.
  public enum Weekday: Int, Sendable {
    case sunday = 0
    case monday = 1
    case tuesday = 2
    case wednesday = 3
    case thursday = 4
    case friday = 5
    case saturday = 6
  }

  public init(
    id: String,
    name: String,
    value: String = "",
    placeholder: String = "Select a date",
    min: String? = nil,
    max: String? = nil,
    weekStart: Weekday = .sunday,
    label: String = "",
    ariaLabel: String? = nil,
    fullWidth: Bool = true,
    disabled: Bool = false,
    class: String = "",
    form: String? = nil,
    range: Bool = false,
    presets: [(value: String, label: String)] = DateRangeValue.presets
  ) {
    self.id = id
    self.name = name
    self.value = value
    self.placeholder = placeholder
    self.min = min
    self.max = max
    self.weekStart = weekStart
    self.labelText = label
    self.ariaLabel = ariaLabel
    self.fullWidth = fullWidth
    self.disabled = disabled
    self.`class` = `class`
    self.form = form
    self.range = range
    self.presets = range ? presets : []
  }

  public func build() -> DOM.Node {
    let selected = range ? nil : CalendarDate.parse(value)
    let rangeValue = range ? DateRangeValue.parse(value) : nil
    let minDate = min.flatMap { CalendarDate.parse($0) }
    let maxDate = max.flatMap { CalendarDate.parse($0) }
    let now = ViewerZone.nowMinutes()
    // The reader's days, both kinds (ViewerZone): a range's instants are
    // drawn as the days they bound.
    let today = ViewerZone.localDay(epochMinutes: now)
    let rangeDays = rangeValue.map { $0.days(now: now) }
    let rangeStart = rangeDays.flatMap { $0.start }
    let rangeEnd = rangeDays.flatMap { $0.end }
    let focused = (selected ?? rangeEnd ?? rangeStart ?? today).clamped(min: minDate, max: maxDate)
    let monthLabelID = "\(id)-month"
    let rootClass = stringIsEmpty(`class`)
      ? "date-picker-view\(fullWidth ? " date-picker-full-width" : "")"
      : "date-picker-view\(fullWidth ? " date-picker-full-width" : "") \(`class`)"
    let rangeParam = rangeValue.map { $0.param } ?? ""
    let month = DatePickerMonthView(
      month: focused,
      selected: selected,
      today: today,
      focused: focused,
      min: minDate,
      max: maxDate,
      weekStart: weekStart.rawValue,
      labelID: monthLabelID,
      isRange: range,
      rangeStart: rangeStart,
      rangeEnd: rangeEnd
    )
    // The months of the year on show, hidden until the caption opens them;
    // the client redraws it, as months or years, as the reader goes.
    let periods = div {
      DatePickerPeriodView(
        kind: .months,
        shown: focused,
        selected: range ? [rangeStart, rangeEnd].compactMap { $0 } : selected.map { [$0] } ?? [],
        today: today,
        focused: focused,
        min: minDate,
        max: maxDate,
        labelID: monthLabelID
      )
    }
    .class("date-picker-periods")
    .hidden()

    var valueInput = input()
      .type(.hidden)
      .name(name)
      .value(range ? rangeParam : selected?.iso ?? "")
      .disabled(disabled)
      .class("date-picker-value")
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
        fallbackName = range ? "Choose dates" : "Choose date"
      }
      triggerAttributes.append(("aria-label", fallbackName))
    }

    let toggleNode = ButtonView(
      icon: IconView(icon: { s in CalendarIconView(size: s) }, size: ButtonView.ButtonSize.medium.iconSize),
      weight: .plain,
      size: .medium,
      disabled: disabled,
      ariaLabel: range ? "Choose dates" : "Choose date",
      class: "date-picker-toggle"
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
        value: range ? rangeValue.map { $0.label } ?? "" : selected?.display ?? "",
        disabled: disabled,
        readonly: true,
        label: labelText,
        fullWidth: fullWidth,
        class: "date-picker-field",
        inputMode: HTML.InputMode.none,
        inputAttributes: triggerAttributes
      )

      toggleNode

      // One day: the month's paging is the popover's header. A range: the
      // presets beside the calendar, the paging over the calendar alone.
      PopoverView(
        id: "\(id)-popover",
        placement: .bottomStart,
        showsArrow: false,
        ariaLabel: range ? "Choose dates" : "Choose date",
        managed: true,
        class: "date-picker-popover",
        header: {
          if !range {
            navigation(title: focused.monthTitle, labelID: monthLabelID)
          }
        },
        body: {
          if range {
            div {
              div {
                for preset in presets {
                  ButtonView(
                    label: preset.label,
                    buttonColor: .gray,
                    weight: .plain,
                    size: .medium,
                    disabled: disabled || !(DateRangeValue.parse(preset.value).map {
                      $0.isWithin(min: minDate, max: maxDate, now: now)
                    } ?? false),
                    fullWidth: true,
                    class: "date-picker-preset",
                    labelFontWeight: fontWeightNormal,
                    contentJustifyContent: .flexStart,
                    borderRadius: .base,
                    data: [("value", preset.value)]
                  )
                  .ariaPressed(stringEquals(preset.value, rangeParam))
                }
              }
              .class("date-picker-presets")
              .role(.group)
              .ariaLabel("Presets")

              div {
                // The range's two ends, named as a year range's are (Year
                // start, Year end in FormDateView): read here, picked below.
                div {
                  TextInputView(
                    id: "\(id)-start", name: "", placeholder: "Date start", value: rangeStart?.display ?? "",
                    readonly: true, label: "Date start", tooltip: "Start date of the range.",
                    class: "date-picker-start", inputMode: HTML.InputMode.none)
                  TextInputView(
                    id: "\(id)-end", name: "", placeholder: "Date end", value: rangeEnd?.display ?? "",
                    readonly: true, label: "Date end", tooltip: "End date of the range.",
                    class: "date-picker-end", inputMode: HTML.InputMode.none)
                }
                .class("date-picker-ends")
                div {
                  navigation(title: focused.monthTitle, labelID: monthLabelID)
                }
                .class("date-picker-navigation")
                div { month }
                  .class("date-picker-grid")
                periods
              }
              .class("date-picker-calendar")
            }
            .class("date-picker-range")
          } else {
            div { month }
              .class("date-picker-grid")
            periods
          }
        },
        footer: {
          div {
            ButtonView(
              label: "Reset", icon: IconView(icon: { s in RotateCounterclockwiseIconView(size: s) }, size: ButtonView.ButtonSize.medium.labelIconSize),
              buttonColor: .blue,
              weight: .plain,
              size: .medium,
              class: "date-picker-reset",
              labelFontWeight: fontWeightNormal
            )
            ButtonView(
              label: "Done",
              icon: IconView(icon: { s in CheckIconView(size: s) }, size: ButtonView.ButtonSize.medium.labelIconSize),
              buttonColor: .blue,
              weight: .plain,
              size: .medium,
              class: "date-picker-done"
            )
          }
          .class("date-picker-footer")
        }
      )
    }
    .class(rootClass)
    .data("disabled", disabled)
    .data("range", range)
    .data("week-start", "\(weekStart.rawValue)")
    .data("min", minDate?.iso ?? "")
    .data("max", maxDate?.iso ?? "")
    .data("open", false)
    .style {
      selector("&") {
        position(.relative)
        display(.inlineBlock)
        fontFamily(typographyFontSans)
      }
      selector("&.date-picker-full-width") { width(perc(100)) }

      // The field is a button in an input's clothes: a text input's inset and
      // height, no caret, no text selection, the base background rather than
      // the read-only grey, and room at the end for the calendar button, as
      // a text input's end icon has.
      descendant(".date-picker-field .text-input-input") {
        paddingInlineEnd(calc(spacing12 + lineHeightSmall22 + spacing8)).important()
        backgroundColor(backgroundColorBase).important()
        cursor(.pointer).important()
        userSelect(.none)
      }
      descendant(".date-picker-field.text-input-disabled .text-input-input") {
        backgroundColor(backgroundColorDisabled).important()
        cursor(cursorNotAllowed).important()
      }
      // Read-only fields drop the text input's focus ring; this one is a
      // control, so it keeps it, and wears it while its calendar is open.
      descendant(".date-picker-field .text-input-input:focus") {
        borderColor(borderColorBlue).important()
        outline(borderWidthBase, .solid, borderColorBlueFocus).important()
        outlineOffset(px(0)).important()
      }
      selector("&[data-open='true'] .date-picker-field .text-input-input") {
        borderColor(borderColorBlue).important()
        outline(borderWidthBase, .solid, borderColorBlueFocus).important()
        outlineOffset(px(0)).important()
      }

      // The calendar button sits inside the field's border, centered in its
      // height, where a text input's end icon sits: a plain button, with no fill
      // and no hover disc to cross the border or the focus ring.
      descendant(".date-picker-toggle") {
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
        selector("\(ButtonView.phoneStep) & .date-picker-toggle") { insetBlockEnd(spacing4).important() }
      }

      // Exactly the field's width, as a dropdown's menu is (user,
      // 2026-10-10): the grid's seven columns share it, never under 32 a
      // day. Border only, no shadow. Under the field, or over it when the
      // viewport has no room below. A container, so its contents lay out
      // by its own width.
      descendant(".date-picker-popover") {
        minWidth(0).important()
        maxWidth(.none).important()
        boxShadow(.none).important()
        boxSizing(.borderBox)
        containerType(.inlineSize)
      }
      descendant(".date-picker-popover:not([data-popover-anchored='true'])") {
        insetInlineStart(0).important()
        insetInlineEnd(0).important()
        width(perc(100)).important()
      }
      descendant(".date-picker-popover:not([data-popover-anchored='true'])[data-placement^='bottom']") {
        top(calc("100% + \(spacing4.value)"))
      }
      descendant(".date-picker-popover:not([data-popover-anchored='true'])[data-placement^='top']") {
        bottom(calc("100% + \(spacing4.value)"))
      }

      descendant(".date-picker-popover .popover-header") {
        padding(spacing8).important()
      }
      // The caption names the month, and opens its year's months; there,
      // the year, and opens its decade's years.
      descendant(".date-picker-heading") {
        display(.flex)
        flex(1)
        justifyContent(.center)
        minWidth(0)
        margin(0)
        fontSize(fontSizeMedium16)
        fontWeight(fontWeightSemiBold)
        lineHeight(lineHeightSmall22)
        color(colorBase)
      }
      // The decade is the top: its caption names it and opens nothing.
      descendant(".date-picker-caption[aria-disabled='true']") {
        pointerEvents(.none)
      }
      descendant(".date-picker-popover .popover-body") {
        padding(spacing8).important()
        overflowY(.auto)
        CSS.Property("overscroll-behavior", "contain")
      }
      descendant(".date-picker-popover .popover-footer") {
        padding(spacing8).important()
      }
      descendant(".date-picker-footer") {
        display(.flex)
        flex(1)
        justifyContent(.spaceBetween)
        alignItems(.center)
        gap(spacing8)
      }

      // A range: the presets' column, then the calendar, while the field is
      // wide enough for both.
      descendant(".date-picker-range") {
        display(.grid)
        gridTemplateColumns("max-content minmax(0, 1fr)")
        gap(spacing8)
      }
      descendant(".date-picker-presets") {
        display(.flex)
        flexDirection(.column)
        gap(spacing4)
        paddingInlineEnd(spacing8)
        borderInlineEnd(borderWidthBase, .solid, borderColorSubtle)
      }
      descendant(".date-picker-preset[aria-pressed='true']") {
        backgroundColor(backgroundColorBlueSubtle).important()
        color(colorBlue).important()
      }
      // The preset in force keeps its blue under the pointer too: the
      // button's hover recolors its label, so the label is held here.
      descendant(".date-picker-preset[aria-pressed='true'] *") {
        color(colorBlue).important()
      }
      descendant(".date-picker-calendar") {
        display(.flex)
        flexDirection(.column)
        gap(spacing8)
        minWidth(0)
      }
      // Date start over Date end, one field a row as every form has it
      // (user, 2026-10-10): side by side, a start could read as the right
      // end of the span.
      descendant(".date-picker-ends") {
        display(.flex)
        flexDirection(.column)
        gap(spacing8)
      }
      descendant(".date-picker-navigation") {
        display(.flex)
        alignItems(.center)
        justifyContent(.spaceBetween)
        gap(spacing8)
      }
      // A popover narrower than the presets and the calendar side by side
      // sets the presets above the calendar, one to a row (user,
      // 2026-10-10): a sidebar's field as a phone's.
      container(maxWidth(maxWidthBreakpointPhoneNarrow)) {
        descendant(".date-picker-range") {
          gridTemplateColumns("minmax(0, 1fr)").important()
        }
        descendant(".date-picker-presets") {
          paddingInlineEnd(0).important()
          paddingBlockEnd(spacing8).important()
          borderInlineEnd(.none).important()
          borderBlockEnd(borderWidthBase, .solid, borderColorSubtle).important()
        }
      }
    }
  }

  /// The month's paging: previous, the month's name—the caption that opens
  /// the year's months—next.
  @HTMLBuilder
  private func navigation(title: String, labelID: String) -> [DOM.Node] {
    ButtonView(
      icon: IconView(icon: { s in ChevronLeftIconView(size: s) }, size: ButtonView.ButtonSize.medium.iconSize),
      weight: .plain,
      size: .medium,
      ariaLabel: "Previous month",
      class: "date-picker-previous"
    )
    h2 {
      ButtonView(
        weight: .plain,
        size: .medium,
        ariaLabel: "\(title), choose month",
        class: "date-picker-caption"
      ) {
        span { title }
          .id(labelID)
          .class("date-picker-month-title")
      }
    }
    .class("date-picker-heading")
    .ariaLive(.polite)
    ButtonView(
      icon: IconView(icon: { s in ChevronRightIconView(size: s) }, size: ButtonView.ButtonSize.medium.iconSize),
      weight: .plain,
      size: .medium,
      ariaLabel: "Next month",
      class: "date-picker-next"
    )
  }
}

#if CLIENT
  import WebAPIs

  private final class DatePickerInstance: @unchecked Sendable {
    /// What the calendar shows: a month's days, a year's months, a decade's
    /// years.
    private enum Pane {
      case days
      case months
      case years
    }

    private let root: DOM.Element
    private let valueInput: HTML.HTMLInputElement?
    private let field: HTML.HTMLInputElement?
    private let toggle: DOM.Element?
    private let popover: DOM.Element?
    private let popoverBody: DOM.Element?
    private let monthTitle: DOM.Element?
    private let grid: DOM.Element?
    /// The months or years grid, the caption's shortcuts.
    private let periods: DOM.Element?
    private let caption: DOM.Element?
    private let previousButton: DOM.Element?
    private let nextButton: DOM.Element?
    private let resetButton: DOM.Element?
    private let doneButton: DOM.Element?
    /// A range picker's presets.
    private let presets: [DOM.Element]
    /// Whether it holds a range of days (`DateRangeValue`) rather than one.
    private let isRange: Bool
    private let weekStart: Int
    private let minDate: CalendarDate?
    private let maxDate: CalendarDate?
    private let monthLabelID: String
    /// The month on show; its day is not used.
    private var shown: CalendarDate
    /// The day that holds the grid's focus.
    private var focused: CalendarDate
    private var pane: Pane = .days
    private var isOpen = false
    private let anchoredPopover: AnchoredPopover?

    init(root: DOM.Element) {
      self.root = root
      self.lifecycle = FilterControlLifecycle(initiallyConnected: root.isConnected)
      valueInput = root.querySelector(".date-picker-value") as? HTML.HTMLInputElement
      field = root.querySelector(".date-picker-field .text-input-input") as? HTML.HTMLInputElement
      toggle = root.querySelector(".date-picker-toggle")
      popover = root.querySelector(".date-picker-popover")
      popoverBody = popover?.querySelector(".popover-body")
      monthTitle = root.querySelector(".date-picker-month-title")
      grid = root.querySelector(".date-picker-grid")
      periods = root.querySelector(".date-picker-periods")
      caption = root.querySelector(".date-picker-caption")
      previousButton = root.querySelector(".date-picker-previous")
      nextButton = root.querySelector(".date-picker-next")
      resetButton = root.querySelector(".date-picker-reset")
      doneButton = root.querySelector(".date-picker-done")
      presets = root.querySelectorAll(".date-picker-preset")
      isRange = stringEquals(root.getAttribute(data("range")) ?? "", "true")
      weekStart = parseInt(root.getAttribute(data("week-start")) ?? "0") ?? 0
      minDate = CalendarDate.parse(root.getAttribute(data("min")) ?? "")
      maxDate = CalendarDate.parse(root.getAttribute(data("max")) ?? "")
      monthLabelID = monthTitle.map { $0.getAttribute("id") ?? "" } ?? ""
      if let popover {
        anchoredPopover = AnchoredPopover(
          popover: popover,
          preferredPlacement: .bottomStart,
          renderInPlace: stringEquals(popover.getAttribute(data("render-in-place")) ?? "", "true"),
          matchAnchorWidth: true,
          gap: 4.0,
          margin: 8.0,
          portalScopeClasses: ["date-picker-view"],
          portalScopeData: [(data("range"), isRange ? "true" : "false")]
        )
      } else {
        anchoredPopover = nil
      }
      let start = CalendarDate.today()
      shown = start
      focused = start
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
      // The field is the keyboard's way in; the button is a target for the
      // pointer, so it takes no Tab stop or assistive-tech name of its own.
      toggle?.setAttribute("tabindex", "-1")
      toggle?.setAttribute("aria-hidden", "true")

      // The server drew the range in the zone the request named; the
      // browser's is the reader's own, so the words are said again in it.
      if isRange, let range = currentRange() {
        field?.value = range.label
      }

      bindEvents()
    }

    // MARK: - Events

    private func bindEvents() {
      if let field {
        _ = field.addEventListener(.click) { [self] _ in
          if self.isControlDisabled() { return }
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
            self.setValue(nil)
            self.setRange(nil)
          }
        }
      }
      if let toggle {
        _ = toggle.addEventListener(.click) { [self] _ in
          if self.isControlDisabled() { return }
          if self.isOpen { self.close(returnFocus: true) } else { self.open(fromKeyboard: false) }
        }
      }
      if let previousButton {
        _ = previousButton.addEventListener(.click) { [self] _ in self.page(by: -1) }
      }
      if let nextButton {
        _ = nextButton.addEventListener(.click) { [self] _ in self.page(by: 1) }
      }
      // The caption opens the year's months, and from there the decade's
      // years; focus stays on it, so a second press goes up again.
      if let caption {
        _ = caption.addEventListener(.click) { [self] _ in
          switch self.pane {
          case .days: self.pane = .months
          case .months: self.pane = .years
          case .years: return
          }
          self.render()
          self.revealSurface(focusTarget: self.caption)
        }
      }
      // Reset empties the field and brings the calendar back to today.
      if let resetButton {
        _ = resetButton.addEventListener(.click) { [self] _ in
          if self.isControlDisabled() { return }
          self.setValue(nil)
          self.setRange(nil)
          self.focused = self.today().clamped(min: self.minDate, max: self.maxDate)
          self.shown = self.focused
          self.pane = .days
          self.render()
        }
      }
      if let doneButton {
        _ = doneButton.addEventListener(.click) { [self] _ in
          self.close(returnFocus: true)
        }
      }
      // A preset selects its days, and stays relative in the value.
      for preset in presets {
        _ = preset.addEventListener(.click) { [self] _ in
          guard let param = preset.getAttribute(data("value")), let range = DateRangeValue.parse(param) else {
            return
          }
          let now = ViewerZone.nowMinutes()
          guard !self.isControlDisabled(), range.isWithin(min: self.minDate, max: self.maxDate, now: now) else {
            return
          }
          self.setRange(range)
          let days = range.days(now: now)
          if let day = days.end ?? days.start {
            self.focused = day.clamped(min: self.minDate, max: self.maxDate)
            self.shown = self.focused
          }
          self.render()
        }
      }
      if let grid {
        _ = grid.addEventListener(.click) { [self] event in
          guard let target = event.target,
            let cell = target.closest(".date-picker-month-day"),
            let iso = cell.getAttribute(data("date")),
            let date = CalendarDate.parse(iso)
          else { return }
          if let disabled = cell.getAttribute("aria-disabled"), stringEquals(disabled, "true") { return }
          self.select(date, fromKeyboard: false)
        }
        _ = grid.addEventListener(.keydown) { [self] event in
          self.handleGridKey(event)
        }
      }
      if let periods {
        _ = periods.addEventListener(.click) { [self] event in
          guard let target = event.target,
            let cell = target.closest(".date-picker-period-cell"),
            let value = parseInt(cell.getAttribute(data("value")) ?? "")
          else { return }
          if let disabled = cell.getAttribute("aria-disabled"), stringEquals(disabled, "true") { return }
          self.pick(value, fromKeyboard: false)
        }
        _ = periods.addEventListener(.keydown) { [self] event in
          self.handlePeriodKey(event)
        }
      }
      // Esc in the months or years steps back a level, before the popover's
      // own Esc (which closes it) hears it; in the days it closes, as ever.
      if let popover {
        for section in popover.querySelectorAll(".popover-header, .popover-body, .popover-footer") {
          _ = section.addEventListener(.keydown) { [self] event in
            guard stringEquals(event.key, "Escape") else { return }
            switch self.pane {
            case .days: return
            case .months: self.pane = .days
            case .years: self.pane = .months
            }
            event.preventDefault()
            event.stopPropagation()
            self.render()
            self.focusActive(visible: true)
          }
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
      // A tap or click anywhere else closes it, as every menu on the page.
      // Judged on the press, not the click: picking a day redraws the grid,
      // and by the click the day pressed is no longer in the page.
      Self.listen()
    }

    private nonisolated(unsafe) static var opened: [DatePickerInstance] = []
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
      markPresets()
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
        for picker in opened where picker.isOpen {
          if !picker.root.contains(target) && !(picker.popover?.contains(target) ?? false) {
            picker.close(returnFocus: false)
          }
        }
      }
    }

    fileprivate static func pruneDisconnected() {
      var kept: [DatePickerInstance] = []
      kept.reserveCapacity(opened.count)
      for picker in opened {
        if picker.shouldPrune() {
          picker.dispose()
        } else {
          kept.append(picker)
        }
      }
      opened = kept
    }

    fileprivate static func disposeOpened(in target: DOM.Element) {
      var kept: [DatePickerInstance] = []
      kept.reserveCapacity(opened.count)
      for picker in opened {
        if picker.shouldDispose(in: target) {
          picker.dispose()
        } else {
          kept.append(picker)
        }
      }
      opened = kept
    }

    private func handleGridKey(_ event: Event) {
      let key = event.key
      // Left and right are the line's directions: in a right-to-left page
      // the next day is to the left.
      let forward = isRightToLeft() ? -1 : 1
      var target: CalendarDate?
      if stringEquals(key, "ArrowLeft") {
        target = focused.adding(days: -forward)
      } else if stringEquals(key, "ArrowRight") {
        target = focused.adding(days: forward)
      } else if stringEquals(key, "ArrowUp") {
        target = focused.adding(days: -7)
      } else if stringEquals(key, "ArrowDown") {
        target = focused.adding(days: 7)
      } else if stringEquals(key, "PageUp") {
        target = focused.adding(months: event.shiftKey ? -12 : -1)
      } else if stringEquals(key, "PageDown") {
        target = focused.adding(months: event.shiftKey ? 12 : 1)
      } else if stringEquals(key, "Home") {
        target = focused.adding(days: -((focused.weekday - weekStart + 7) % 7))
      } else if stringEquals(key, "End") {
        target = focused.adding(days: 6 - (focused.weekday - weekStart + 7) % 7)
      } else if stringEquals(key, "Enter") || stringEquals(key, " ") {
        event.preventDefault()
        if focused.isWithin(min: minDate, max: maxDate) {
          select(focused, fromKeyboard: true)
        }
        return
      }
      guard let target else { return }
      event.preventDefault()
      moveFocus(to: target)
    }

    private func handlePeriodKey(_ event: Event) {
      let key = event.key
      let forward = isRightToLeft() ? -1 : 1
      let isMonths: Bool
      switch pane {
      case .days: return
      case .months: isMonths = true
      case .years: isMonths = false
      }
      // The cell's place in its row of three.
      let column: Int
      if isMonths {
        column = (focused.month - 1) % 3
      } else {
        column = (focused.year - DatePickerPeriodView.decadeStart(shown.year) + 1) % 3
      }
      var step: Int?
      if stringEquals(key, "ArrowLeft") {
        step = -forward
      } else if stringEquals(key, "ArrowRight") {
        step = forward
      } else if stringEquals(key, "ArrowUp") {
        step = -3
      } else if stringEquals(key, "ArrowDown") {
        step = 3
      } else if stringEquals(key, "Home") {
        step = -column
      } else if stringEquals(key, "End") {
        step = 2 - column
      } else if stringEquals(key, "PageUp") {
        step = isMonths ? -12 : -10
      } else if stringEquals(key, "PageDown") {
        step = isMonths ? 12 : 10
      } else if stringEquals(key, "Enter") || stringEquals(key, " ") {
        event.preventDefault()
        let value = isMonths ? focused.month : focused.year
        let allowed =
          isMonths
          ? DatePickerPeriodView.isMonthWithin(year: focused.year, month: focused.month, min: minDate, max: maxDate)
          : DatePickerPeriodView.isYearWithin(focused.year, min: minDate, max: maxDate)
        if allowed { pick(value, fromKeyboard: true) }
        return
      }
      guard let step else { return }
      event.preventDefault()
      movePeriodFocus(by: step, isMonths: isMonths)
    }

    /// Moves the months' or years' focus a number of cells on, held within
    /// the bounds; past the grid's edge the next year or decade is drawn.
    private func movePeriodFocus(by step: Int, isMonths: Bool) {
      let previous = focused
      if isMonths {
        var index = DatePickerPeriodView.monthIndex(focused) + step
        if let minDate { index = Swift.max(index, DatePickerPeriodView.monthIndex(minDate)) }
        if let maxDate { index = Swift.min(index, DatePickerPeriodView.monthIndex(maxDate)) }
        let year = index >= 0 ? index / 12 : (index - 11) / 12
        focused = day(year: year, month: index - year * 12 + 1)
      } else {
        var year = focused.year + step
        if let minDate { year = Swift.max(year, minDate.year) }
        if let maxDate { year = Swift.min(year, maxDate.year) }
        focused = day(year: year, month: focused.month)
      }
      let start = DatePickerPeriodView.decadeStart(shown.year)
      let onPage = isMonths ? focused.year == shown.year : focused.year >= start - 1 && focused.year <= start + 10
      if onPage {
        let oldValue = isMonths ? previous.month : previous.year
        periods?.querySelector("[data-value=\"\(oldValue)\"]")?.setAttribute("tabindex", "-1")
        periods?.querySelector("[data-value=\"\(isMonths ? focused.month : focused.year)\"]")?
          .setAttribute("tabindex", "0")
      } else {
        shown = focused
        render()
      }
      focusActive(visible: true)
    }

    /// The focused day carried to another month: its day of the month where
    /// that month has it, else the month's last, then held within the bounds.
    private func day(year: Int, month: Int) -> CalendarDate {
      CalendarDate(
        year: year, month: month, day: Swift.min(focused.day, CalendarDate.daysInMonth(year: year, month: month))
      ).clamped(min: minDate, max: maxDate)
    }

    /// A month picked goes back to its days; a year, to its months.
    private func pick(_ value: Int, fromKeyboard: Bool) {
      switch pane {
      case .days:
        return
      case .months:
        focused = day(year: shown.year, month: value)
        pane = .days
      case .years:
        focused = day(year: value, month: focused.month)
        pane = .months
      }
      shown = focused
      render()
      focusActive(visible: fromKeyboard)
    }

    /// Tab stays in the calendar while it is open, coming round at either end.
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

    private func currentValue() -> CalendarDate? {
      isRange ? nil : CalendarDate.parse(valueInput?.value ?? "")
    }

    private func currentRange() -> DateRangeValue? {
      isRange ? DateRangeValue.parse(valueInput?.value ?? "") : nil
    }

    /// Today, the reader's.
    private func today() -> CalendarDate {
      CalendarDate.today()
    }

    private func open(fromKeyboard: Bool) {
      guard let popover else { return }
      syncDisabled()
      if isControlDisabled() { return }
      lifecycle.noteConnected(isConnected)
      let days = currentRange().map { $0.days() }
      let start = (currentValue() ?? days?.end ?? days?.start ?? today()).clamped(min: minDate, max: maxDate)
      focused = start
      shown = start
      pane = .days
      render()
      isOpen = true
      if !Self.opened.contains(where: { $0.number == number }) { Self.opened.append(self) }
      popover.setAttribute(data("open"), true)
      root.setAttribute(data("open"), true)
      field?.setAttribute("aria-expanded", "true")
      position()
      let activeDay = focusDay(visible: fromKeyboard)
      ScrollPort.revealManagedSurface(surface: popover, scrollable: popoverBody, focusTarget: activeDay)
    }

    private func close(returnFocus: Bool) {
      guard isOpen else { return }
      isOpen = false
      Self.opened.removeAll { $0.number == number }
      anchoredPopover?.unmount()
      popover?.setAttribute(data("open"), false)
      root.setAttribute(data("open"), false)
      field?.setAttribute("aria-expanded", "false")
      popover?.style.setProperty("translate", "")
      ScrollPort.resetManagedSurface(scrollable: popoverBody)
      if returnFocus {
        field?.focus(DOM.FocusOptions(preventScroll: true))
      }
    }

    /// Picks the day, or unpicks the day already picked. The field shows it
    /// at once and the calendar stays open until Done, Esc or a tap outside.
    private func select(_ date: CalendarDate, fromKeyboard: Bool) {
      if isRange {
        // The first day starts a range, open at its end; the second closes
        // it, whichever comes first. A third starts again.
        if let current = currentRange(), !current.isRelative, case .instant? = current.start,
          case .none = current.end, let first = current.days().start
        {
          setRange(DateRangeValue.fixed(first, date))
        } else {
          setRange(DateRangeValue.fixed(date, nil))
        }
      } else if let current = currentValue(), current.isSameDay(as: date) {
        setValue(nil)
      } else {
        setValue(date)
      }
      focused = date
      shown = date
      render()
      let activeDay = focusDay(visible: fromKeyboard)
      revealSurface(focusTarget: activeDay)
    }

    private func setValue(_ date: CalendarDate?) {
      guard !isRange else { return }
      valueInput?.value = date?.iso ?? ""
      field?.value = date?.display ?? ""
      valueInput?.dispatchEvent(.input)
      valueInput?.dispatchEvent(.change)
    }

    private func setRange(_ range: DateRangeValue?) {
      guard isRange else { return }
      valueInput?.value = range.map { $0.param } ?? ""
      field?.value = range.map { $0.label } ?? ""
      valueInput?.dispatchEvent(.input)
      valueInput?.dispatchEvent(.change)
    }

    /// The preset in force pressed, the others not.
    private func markPresets() {
      let param = valueInput?.value ?? ""
      let now = ViewerZone.nowMinutes()
      for preset in presets {
        let value = preset.getAttribute(data("value")) ?? ""
        let pressed = stringEquals(value, param)
        preset.setAttribute("aria-pressed", pressed ? "true" : "false")
        let allowed = !isControlDisabled() && (DateRangeValue.parse(value).map {
          $0.isWithin(min: minDate, max: maxDate, now: now)
        } ?? false)
        if allowed { preset.removeAttribute("disabled") } else { preset.setAttribute("disabled", "") }
      }
    }

    /// Pages a month in the days, a year in the months, a decade in the
    /// years. When re-rendering disables or detaches the focused navigation
    /// button, moves focus to the active cell so Escape and Tab handling stay
    /// inside the calendar.
    private func page(by direction: Int) {
      let activeControl = document.activeElement
      let activeWasNavigation: Bool = {
        guard let activeControl else { return false }
        if let prev = previousButton, activeControl.id == prev.id || prev.contains(activeControl) {
          return true
        }
        if let next = nextButton, activeControl.id == next.id || next.contains(activeControl) {
          return true
        }
        if let cap = caption, activeControl.id == cap.id || cap.contains(activeControl) {
          return true
        }
        return false
      }()

      let months: Int
      switch pane {
      case .days: months = direction
      case .months: months = direction * 12
      case .years: months = direction * 120
      }
      focused = focused.adding(months: months).clamped(min: minDate, max: maxDate)
      shown = focused
      render()
      if isOpen { anchoredPopover?.reposition() }

      let controlBecameUnfocusable: Bool = {
        guard let activeControl else { return false }
        if !activeControl.isConnected || activeControl.hasAttribute("disabled") {
          return true
        }
        if activeControl.closest("[disabled], [hidden], [inert]") != nil {
          return true
        }
        return false
      }()
      let focusLeftPopover: Bool = {
        guard let popover else { return false }
        guard let currentActive = document.activeElement else { return true }
        return !popover.contains(currentActive)
      }()
      if activeWasNavigation && (controlBecameUnfocusable || focusLeftPopover) {
        focusActive(visible: true)
      } else {
        revealSurface(focusTarget: document.activeElement)
      }
    }

    private func moveFocus(to date: CalendarDate) {
      let target = date.clamped(min: minDate, max: maxDate)
      if target.isSameMonth(as: shown) {
        grid?.querySelector("[data-date=\"\(focused.iso)\"]")?.setAttribute("tabindex", "-1")
        focused = target
        grid?.querySelector("[data-date=\"\(focused.iso)\"]")?.setAttribute("tabindex", "0")
      } else {
        focused = target
        shown = target
        render()
      }
      let activeDay = focusDay(visible: true)
      revealSurface(focusTarget: activeDay)
    }

    @discardableResult
    private func focusDay(visible: Bool) -> DOM.Element? {
      let cell = grid?.querySelector("[data-date=\"\(focused.iso)\"]")
      cell?.focus(DOM.FocusOptions(preventScroll: true, focusVisible: visible))
      return cell
    }

    /// Focuses the active cell of the grid on show and reveals it inside the
    /// popover and viewport.
    private func focusActive(visible: Bool) {
      let activeTarget: DOM.Element?
      switch pane {
      case .days:
        activeTarget = focusDay(visible: visible)
      case .months:
        let cell = periods?.querySelector("[data-value=\"\(focused.month)\"]")
        cell?.focus(DOM.FocusOptions(preventScroll: true, focusVisible: visible))
        activeTarget = cell
      case .years:
        let cell = periods?.querySelector("[data-value=\"\(focused.year)\"]")
        cell?.focus(DOM.FocusOptions(preventScroll: true, focusVisible: visible))
        activeTarget = cell
      }
      revealSurface(focusTarget: activeTarget)
    }

    private func revealSurface(focusTarget: DOM.Element?) {
      guard isOpen, let popover else { return }
      anchoredPopover?.reposition()
      ScrollPort.revealManagedSurface(surface: popover, scrollable: popoverBody, focusTarget: focusTarget)
    }

    /// Draws the month, year or decade on show, and bars paging past the
    /// bounds.
    private func render() {
      let days = currentRange().map { $0.days() }
      let view = DatePickerMonthView(
        month: shown,
        selected: currentValue(),
        today: today(),
        focused: focused,
        min: minDate,
        max: maxDate,
        weekStart: weekStart,
        labelID: monthLabelID,
        isRange: isRange,
        rangeStart: days?.start,
        rangeEnd: days?.end
      )
      markPresets()
      ((popover ?? root).querySelector(".date-picker-start .text-input-input") as? HTML.HTMLInputElement)?.value =
        days?.start?.display ?? ""
      ((popover ?? root).querySelector(".date-picker-end .text-input-input") as? HTML.HTMLInputElement)?.value =
        days?.end?.display ?? ""
      let kind: DatePickerPeriodView.Kind
      switch pane {
      case .days:
        monthTitle?.textContent = shown.monthTitle
        caption?.setAttribute("aria-label", "\(shown.monthTitle), choose month")
        caption?.removeAttribute("aria-disabled")
        previousButton?.setAttribute("aria-label", "Previous month")
        nextButton?.setAttribute("aria-label", "Next month")
        grid?.innerHTML = view.render()
        grid?.removeAttribute("hidden")
        periods?.setAttribute("hidden", "")
        let shownIndex = shown.year * 12 + shown.month
        setDisabled(previousButton, minDate.map { $0.year * 12 + $0.month >= shownIndex } ?? false)
        setDisabled(nextButton, maxDate.map { $0.year * 12 + $0.month <= shownIndex } ?? false)
        return
      case .months:
        kind = .months
        caption?.setAttribute("aria-label", "\(shown.year), choose year")
        caption?.removeAttribute("aria-disabled")
        previousButton?.setAttribute("aria-label", "Previous year")
        nextButton?.setAttribute("aria-label", "Next year")
        setDisabled(previousButton, minDate.map { $0.year >= shown.year } ?? false)
        setDisabled(nextButton, maxDate.map { $0.year <= shown.year } ?? false)
      case .years:
        kind = .years
        let start = DatePickerPeriodView.decadeStart(shown.year)
        caption?.setAttribute("aria-label", DatePickerPeriodView.title(kind: .years, shown: shown))
        caption?.setAttribute("aria-disabled", "true")
        previousButton?.setAttribute("aria-label", "Previous decade")
        nextButton?.setAttribute("aria-label", "Next decade")
        setDisabled(previousButton, minDate.map { $0.year >= start } ?? false)
        setDisabled(nextButton, maxDate.map { $0.year <= start + 9 } ?? false)
      }
      monthTitle?.textContent = DatePickerPeriodView.title(kind: kind, shown: shown)
      let selected: [CalendarDate]
      if isRange {
        selected = [days?.start, days?.end].compactMap { $0 }
      } else {
        selected = currentValue().map { [$0] } ?? []
      }
      periods?.innerHTML = DatePickerPeriodView(
        kind: kind,
        shown: shown,
        selected: selected,
        today: today(),
        focused: focused,
        min: minDate,
        max: maxDate,
        labelID: monthLabelID
      ).render()
      periods?.removeAttribute("hidden")
      grid?.setAttribute("hidden", "")
    }

    private func setDisabled(_ button: DOM.Element?, _ disabled: Bool) {
      guard let button else { return }
      if disabled {
        button.setAttribute("disabled", "true")
      } else {
        button.removeAttribute("disabled")
      }
    }

    // MARK: - Placement

    private func isRightToLeft() -> Bool {
      stringEquals(window.getComputedStyle(root).getPropertyValue("direction"), "rtl")
    }

    /// Anchors the calendar popover in the top layer (with portal fallback),
    /// flipping above the field and clamping to the viewport whenever needed.
    private func position() {
      guard let anchoredPopover else { return }
      let anchorElement: DOM.Element = field ?? root
      anchoredPopover.mount(anchoredTo: anchorElement)
    }
  }

  public class DatePickerHydration: @unchecked Sendable {
    public static nonisolated(unsafe) var instance: DatePickerHydration?
    private var instances: [DatePickerInstance] = []

    public init() {
      for root in document.querySelectorAll(".date-picker-view") {
        hydrate(element: root)
      }
    }

    private func pruneDisconnectedInstances() {
      var kept: [DatePickerInstance] = []
      kept.reserveCapacity(instances.count)
      for picker in instances {
        if picker.shouldPrune() {
          picker.dispose()
        } else {
          kept.append(picker)
        }
      }
      instances = kept
      DatePickerInstance.pruneDisconnected()
    }

    public static func hydrateIfPresent() {
      instance?.pruneDisconnectedInstances()
      guard document.querySelector(".date-picker-view") != nil else { return }
      if let instance {
        for root in document.querySelectorAll(".date-picker-view") {
          instance.hydrate(element: root)
        }
      } else {
        instance = DatePickerHydration()
      }
    }

    private init(binding: Bool) {}

    public static func shared() -> DatePickerHydration {
      if let instance { return instance }
      let created = DatePickerHydration(binding: false)
      instance = created
      return created
    }

    /// Binds one picker; one already bound is left as it is.
    public func hydrate(element: DOM.Element) {
      if let _ = element.getAttribute(data("hydrated")) { return }
      pruneDisconnectedInstances()
      instances.append(DatePickerInstance(root: element))
    }

    /// Synchronizes disabled state across visible controls and the named hidden value input.
    public static func setDisabled(_ disabled: Bool, in root: DOM.Element) {
      if let instance {
        for control in instance.instances where control.isInside(root) {
          control.setDisabled(disabled)
        }
      }
      setUnhydratedFilterControlsDisabled(
        disabled, in: root, viewClass: "date-picker-view",
        controls: ".date-picker-value, .date-picker-field .text-input-input, .date-picker-toggle")
    }

    /// Disposes any date picker instances at or inside `root` (and prunes
    /// already disconnected instances) before `root` is removed from the DOM.
    public static func dispose(in root: DOM.Element) {
      if let hydration = instance {
        var kept: [DatePickerInstance] = []
        kept.reserveCapacity(hydration.instances.count)
        for picker in hydration.instances {
          if picker.shouldDispose(in: root) {
            picker.dispose()
          } else {
            kept.append(picker)
          }
        }
        hydration.instances = kept
      }
      DatePickerInstance.disposeOpened(in: root)
    }
  }

  public enum DatePickerFactory {
    public static func createElement(
      id: String,
      name: String,
      value: String = "",
      placeholder: String = "Select a date",
      min: String? = nil,
      max: String? = nil,
      weekStart: DatePickerView.Weekday = .sunday,
      ariaLabel: String? = nil,
      fullWidth: Bool = true,
      class: String = "",
      range: Bool = false,
      hydrator: DatePickerHydration? = nil
    ) -> DOM.Element {
      let view = DatePickerView(
        id: id,
        name: name,
        value: value,
        placeholder: placeholder,
        min: min,
        max: max,
        weekStart: weekStart,
        ariaLabel: ariaLabel,
        fullWidth: fullWidth,
        class: `class`,
        range: range
      )
      let element = renderDetachedElement(view.render())
      hydrator?.hydrate(element: element)
      return element
    }
  }
#endif
