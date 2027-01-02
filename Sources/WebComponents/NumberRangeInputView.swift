import CSSBuilder
import CSSOMBuilder
import DesignTokens
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import WebTypes

// NumberRangeInputView builds on both sides so NumberRangeInputFactory can
// draw one on the client (the filter bar adds fields there). build() stays
// embedded-safe: stringIsEmpty/stringEquals, `if let` rather than `== nil`
// on a String?.

/// A field that holds a range of numbers, picked as a date range is: one
/// field in its place (its words: "1000–5000", "From 1000", "Up to 5000"),
/// opening a dropdown with the range's two ends, one over the other—"Cost
/// start", "Cost end"—each a decimal (a cost to the cent and below), either
/// left empty for an open end (user, 2026-10-15). A hidden input carries the
/// range under `name` as one value (`NumberRangeValue`, `1000..5000`,
/// `..5000`, `1000..`), empty when both ends are; the ends submit nothing of
/// their own.
public struct NumberRangeInputView: HTMLContent {
  let id: String
  let name: String
  /// `start..end`; empty for none.
  let value: String
  /// What the range is of: the field's placeholder ("Cost") and its ends'
  /// labels ("Cost start", "Cost end").
  let label: String
  /// Explicit accessible name for the combobox trigger; defaults to `label`
  /// (or `"Range"` when empty).
  let ariaLabel: String?
  let fullWidth: Bool
  let disabled: Bool
  let `class`: String

  public init(
    id: String,
    name: String,
    value: String = "",
    label: String = "",
    ariaLabel: String? = nil,
    fullWidth: Bool = true,
    disabled: Bool = false,
    class: String = ""
  ) {
    self.id = id
    self.name = name
    self.value = value
    self.label = label
    self.ariaLabel = ariaLabel
    self.fullWidth = fullWidth
    self.disabled = disabled
    self.`class` = `class`
  }

  /// The value a form submits for two typed ends.
  static func param(start: String, end: String) -> String {
    NumberRangeValue.from(start: start, end: end)?.param ?? ""
  }

  /// The field's words for two typed ends; empty for none.
  static func words(start: String, end: String) -> String {
    NumberRangeValue.from(start: start, end: end)?.label ?? ""
  }

  public func build() -> DOM.Node {
    let range = NumberRangeValue.parse(value)
    let rootClass = stringIsEmpty(`class`)
      ? "number-range-input-view\(fullWidth ? " number-range-input-full-width" : "")"
      : "number-range-input-view\(fullWidth ? " number-range-input-full-width" : "") \(`class`)"
    let named = stringIsEmpty(label) ? "Range" : label
    let accessibleName: String
    if let explicit = ariaLabel, !stringIsEmpty(explicit) {
      accessibleName = explicit
    } else {
      accessibleName = named
    }
    let triggerAttributes: [(String, String)] = [
      ("role", "combobox"),
      ("aria-haspopup", "dialog"),
      ("aria-expanded", "false"),
      ("aria-controls", "\(id)-popover"),
      ("aria-label", accessibleName),
    ]

    return div {
      input()
        .type(.hidden)
        .name(name)
        .value(range?.param ?? "")
        .disabled(disabled)
        .class("number-range-input-value")

      TextInputView(
        id: id,
        name: "",
        placeholder: named,
        value: range?.label ?? "",
        disabled: disabled,
        readonly: true,
        fullWidth: fullWidth,
        class: "number-range-input-field",
        inputMode: HTML.InputMode.none,
        inputAttributes: triggerAttributes
      )

      // A dropdown's mark, turning as its menu opens.
      AnimatedUpDownChevronView(id: "\(id)-chevron", expanded: false, size: fontSizeMedium16, class: "number-range-input-indicator")

      PopoverView(
        id: "\(id)-popover",
        placement: .bottomStart,
        showsArrow: false,
        ariaLabel: named,
        managed: true,
        class: "number-range-input-popover",
        body: {
          // Start over end, one field a row, as a date range's ends.
          div {
            TextInputView(
              id: "\(id)-start", name: "", placeholder: "\(named) start", value: range?.start ?? "",
              type: .number, disabled: disabled, label: "\(named) start", tooltip: "Start of the range, included.",
              fullWidth: true, class: "number-range-input-start", inputMode: .decimal,
              inputAttributes: [("step", "any")])
            TextInputView(
              id: "\(id)-end", name: "", placeholder: "\(named) end", value: range?.end ?? "",
              type: .number, disabled: disabled, label: "\(named) end", tooltip: "End of the range, included.",
              fullWidth: true, class: "number-range-input-end", inputMode: .decimal,
              inputAttributes: [("step", "any")])
            div { "" }
              .id("\(id)-error")
              .class("number-range-input-error")
              .role(.alert)
              .hidden()
          }
          .class("number-range-input-ends")
        }
      )
    }
    .class(rootClass)
    .data("disabled", disabled)
    .style {
      selector("&") {
        position(.relative)
        display(.inlineBlock)
        fontFamily(typographyFontSans)
      }
      selector("&.number-range-input-full-width") { width(perc(100)) }
      // A control, read only: a pointer, the base ground, room for the mark.
      descendant(".number-range-input-field .text-input-input") {
        paddingInlineEnd(calc(spacing12 + fontSizeMedium16 + spacing12)).important()
        backgroundColor(backgroundColorBase).important()
        cursor(.pointer).important()
        userSelect(.none)
      }
      descendant(".number-range-input-field .text-input-input:focus") {
        borderColor(borderColorBlue).important()
        outline(borderWidthBase, .solid, borderColorBlueFocus).important()
        outlineOffset(px(0)).important()
      }
      selector("&[data-open='true'] .number-range-input-field .text-input-input") {
        borderColor(borderColorBlue).important()
        outline(borderWidthBase, .solid, borderColorBlueFocus).important()
        outlineOffset(px(0)).important()
      }
      // Where a select's chevron sits: 12 inside the border, centered.
      descendant(".number-range-input-indicator") {
        position(.absolute)
        insetInlineEnd(calc(borderWidthBase + spacing12))
        top(perc(50))
        transform("translateY(-50%)")
        pointerEvents(.none)
        color(colorBase)
      }
      // Exactly the field's width, as a dropdown's menu is; under it, border
      // only.
      descendant(".number-range-input-popover") {
        minWidth(0).important()
        maxWidth(.none).important()
        boxShadow(.none).important()
        boxSizing(.borderBox)
      }
      descendant(".number-range-input-popover:not([data-popover-anchored='true'])") {
        insetInlineStart(0).important()
        insetInlineEnd(0).important()
        width(perc(100)).important()
        top(calc("100% + \(spacing4.value)"))
      }
      descendant(".number-range-input-ends") {
        display(.flex)
        flexDirection(.column)
        gap(spacing8)
      }
      descendant(".number-range-input-error") {
        fontSize(fontSizeMedium16)
        lineHeight(lineHeightSmall22)
        color(colorRed)
        margin(0)
      }
      selector(
        "& .number-range-input-field .text-input-input[aria-invalid='true']",
        "& .number-range-input-start .text-input-input[aria-invalid='true']",
        "& .number-range-input-end .text-input-input[aria-invalid='true']"
      ) {
        borderColor(borderColorRed).important()
        outline(borderWidthBase, .solid, borderColorRed).important()
        outlineOffset(px(0)).important()
      }
      // A phone's controls one size down (`ButtonView.phoneStep`): the ends
      // a medium field's 40, not 48.
      media(maxWidth(maxWidthBreakpointPhoneNarrow)) {
        selector("\(ButtonView.phoneStep) & .number-range-input-ends .text-input-input") {
          padding(spacing8).important()
        }
      }
    }
  }
}

#if CLIENT
  import WebAPIs

  private final class NumberRangeInputInstance: @unchecked Sendable {
    private let root: DOM.Element
    private let valueInput: HTML.HTMLInputElement?
    private let field: HTML.HTMLInputElement?
    private let popover: DOM.Element?
    private let startInput: HTML.HTMLInputElement?
    private let endInput: HTML.HTMLInputElement?
    private let errorElement: DOM.Element?
    private let errorID: String
    private let chevron: AnimatedUpDownChevronInstance?
    private var isOpen = false
    private var focusOutTimer: Int32 = 0
    private var lifecycle: FilterControlLifecycle
    private let anchoredPopover: AnchoredPopover?

    init(root: DOM.Element) {
      self.root = root
      self.lifecycle = FilterControlLifecycle(initiallyConnected: root.isConnected)
      valueInput = root.querySelector(".number-range-input-value") as? HTML.HTMLInputElement
      field = root.querySelector(".number-range-input-field .text-input-input") as? HTML.HTMLInputElement
      popover = root.querySelector(".number-range-input-popover")
      startInput = root.querySelector(".number-range-input-start .text-input-input") as? HTML.HTMLInputElement
      endInput = root.querySelector(".number-range-input-end .text-input-input") as? HTML.HTMLInputElement
      errorElement = root.querySelector(".number-range-input-error")
      errorID = errorElement?.getAttribute("id") ?? ""
      chevron = AnimatedUpDownChevronInstance(element: root)
      if let popover {
        anchoredPopover = AnchoredPopover(
          popover: popover,
          preferredPlacement: .bottomStart,
          renderInPlace: stringEquals(popover.getAttribute(data("render-in-place")) ?? "", "true"),
          matchAnchorWidth: true,
          gap: 4.0,
          margin: 8.0,
          portalScopeClasses: ["number-range-input-view"]
        )
      } else {
        anchoredPopover = nil
      }
      root.setAttribute(data("hydrated"), true)
      syncDisabled()
      NumberRangeInputHydration.ensureSubmitValidation()
      if let field {
        field.setAttribute("role", "combobox")
        field.setAttribute("aria-haspopup", "dialog")
        field.setAttribute("aria-expanded", "false")
        if let popover, let popoverID = popover.getAttribute("id") { field.setAttribute("aria-controls", popoverID) }
        _ = field.addEventListener(.click) { [self] _ in
          if self.isControlDisabled() { return }
          if self.isOpen { self.close(returnFocus: false) } else { self.open() }
        }
        _ = field.addEventListener(.keydown) { [self] event in
          if self.isControlDisabled() { return }
          let key = event.key
          if stringEquals(key, "Enter") || stringEquals(key, " ") || stringEquals(key, "ArrowDown") {
            event.preventDefault()
            self.open()
          } else if stringEquals(key, "Backspace") || stringEquals(key, "Delete") {
            event.preventDefault()
            self.startInput?.value = ""
            self.endInput?.value = ""
            self.commit()
          }
        }
      }
      for end in [startInput, endInput] {
        guard let end else { continue }
        _ = end.addEventListener(.input) { [self] _ in
          if self.isControlDisabled() { return }
          self.commit()
        }
        _ = end.addEventListener(.focus) { [self] _ in
          guard self.isOpen, let popover = self.popover else { return }
          ScrollPort.revealManagedSurface(surface: popover, scrollable: nil, focusTarget: end)
        }
      }
      if let popover {
        _ = popover.addEventListener(.keydown) { [self] event in
          guard stringEquals(event.key, "Escape") else { return }
          event.preventDefault()
          event.stopPropagation()
          self.close(returnFocus: true)
        }
      }
      _ = root.addEventListener(.keydown) { [self] event in
        guard self.isOpen, stringEquals(event.key, "Escape") else { return }
        event.preventDefault()
        event.stopPropagation()
        self.close(returnFocus: true)
      }
      _ = root.addEventListener("focusout") { [self] _ in
        guard !self.lifecycle.disposed, self.isOpen else { return }
        if self.focusOutTimer != 0 {
          window.clearTimeout(self.focusOutTimer)
          self.focusOutTimer = 0
        }
        self.focusOutTimer = window.setTimeout(0) { [self] in
          self.focusOutTimer = 0
          guard !self.lifecycle.disposed, self.isOpen else { return }
          if let active = document.activeElement,
            self.root.contains(active) || (self.popover?.contains(active) ?? false)
          {
            return
          }
          self.close(returnFocus: false)
        }
      }
      // A press anywhere else closes it, as every menu on the page.
      Self.listen()
    }

    private nonisolated(unsafe) static var opened: [NumberRangeInputInstance] = []
    private nonisolated(unsafe) static var listening = false
    private nonisolated(unsafe) static var made = 0
    private lazy var number: Int = {
      Self.made += 1
      return Self.made
    }()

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
        valueInput?.setAttribute("disabled", "")
        startInput?.setAttribute("disabled", "")
        endInput?.setAttribute("disabled", "")
        close(returnFocus: false)
      } else {
        field?.removeAttribute("disabled")
        valueInput?.removeAttribute("disabled")
        startInput?.removeAttribute("disabled")
        endInput?.removeAttribute("disabled")
      }
    }

    /// Validates this range for enclosing `form` submission. Returns
    /// `true` when valid/empty/not-applicable, or `false` after reopening the
    /// popover and surfacing the accessible range error.
    fileprivate func validateForSubmit(form: DOM.Element) -> Bool {
      guard isConnected, !lifecycle.disposed, !isControlDisabled() else { return true }
      if let field, !FieldValidationHydration.isEnabled(field) { return true }
      let owner: DOM.Element?
      if let valueInput, let formAttr = valueInput.getAttribute("form"), !stringIsEmpty(formAttr) {
        owner = document.getElementById(formAttr)
      } else {
        owner = root.closest("form")
      }
      guard owner?.id == form.id else { return true }
      let state = NumberRangeValue.validate(start: startInput?.value ?? "", end: endInput?.value ?? "")
      switch state {
      case .empty, .valid:
        return true
      case .invalidEnd:
        commit()
        open(focusTarget: endInput)
        return false
      case .invalidStart, .invalidBoth, .inverted:
        commit()
        open(focusTarget: startInput)
        return false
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
      if focusOutTimer != 0 {
        window.clearTimeout(focusOutTimer)
        focusOutTimer = 0
      }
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
      var kept: [NumberRangeInputInstance] = []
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
      var kept: [NumberRangeInputInstance] = []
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

    private func open(focusTarget: DOM.Element? = nil) {
      guard let popover else { return }
      syncDisabled()
      if isControlDisabled() { return }
      lifecycle.noteConnected(isConnected)
      let target = focusTarget ?? startInput ?? field
      if !isOpen {
        isOpen = true
        if !Self.opened.contains(where: { $0.number == number }) { Self.opened.append(self) }
        popover.setAttribute(data("open"), true)
        root.setAttribute(data("open"), true)
        field?.setAttribute("aria-expanded", "true")
        chevron?.morph(toExpanded: true)
        let anchorElement: DOM.Element = field ?? root
        anchoredPopover?.mount(anchoredTo: anchorElement)
      } else {
        anchoredPopover?.reposition()
      }
      target?.focus(DOM.FocusOptions(preventScroll: true))
      ScrollPort.revealManagedSurface(surface: popover, scrollable: nil, focusTarget: target)
    }

    private func close(returnFocus: Bool) {
      guard isOpen else { return }
      isOpen = false
      Self.opened.removeAll { $0.number == number }
      anchoredPopover?.unmount()
      popover?.setAttribute(data("open"), false)
      root.setAttribute(data("open"), false)
      field?.setAttribute("aria-expanded", "false")
      chevron?.morph(toExpanded: false)
      if returnFocus { field?.focus(DOM.FocusOptions(preventScroll: true)) }
    }

    private func setError(_ message: String?, invalidStart: Bool, invalidEnd: Bool) {
      if invalidStart {
        startInput?.setAttribute("aria-invalid", "true")
      } else {
        startInput?.removeAttribute("aria-invalid")
      }
      if invalidEnd {
        endInput?.setAttribute("aria-invalid", "true")
      } else {
        endInput?.removeAttribute("aria-invalid")
      }
      let hasError: Bool
      if case .some = message {
        hasError = true
      } else {
        hasError = false
      }
      if hasError {
        field?.setAttribute("aria-invalid", "true")
      } else {
        field?.removeAttribute("aria-invalid")
      }
      if let errorElement {
        if let message {
          errorElement.textContent = message
          errorElement.removeAttribute("hidden")
        } else {
          errorElement.textContent = ""
          errorElement.setAttribute("hidden", "")
        }
      }
      if !stringIsEmpty(errorID) {
        updateDescribedBy(on: field, include: hasError)
        updateDescribedBy(on: startInput, include: invalidStart)
        updateDescribedBy(on: endInput, include: invalidEnd)
      }
    }

    private func updateDescribedBy(on element: DOM.Element?, include: Bool) {
      guard let element else { return }
      let updated = DropdownValidationARIA.updatingDescribedBy(
        element.getAttribute("aria-describedby"), token: errorID, include: include)
      if case .some(let value) = updated {
        element.setAttribute("aria-describedby", value)
      } else {
        element.removeAttribute("aria-describedby")
      }
    }

    /// The value and the field's words, from the ends as typed.
    private func commit() {
      let state = NumberRangeValue.validate(start: startInput?.value ?? "", end: endInput?.value ?? "")
      switch state {
      case .empty:
        setError(nil, invalidStart: false, invalidEnd: false)
        field?.value = ""
        valueInput?.value = ""
      case .valid(let range):
        setError(nil, invalidStart: false, invalidEnd: false)
        field?.value = range.label
        valueInput?.value = range.param
      case .invalidStart:
        setError("Enter a valid start number.", invalidStart: true, invalidEnd: false)
        field?.value = ""
        valueInput?.value = ""
      case .invalidEnd:
        setError("Enter a valid end number.", invalidStart: false, invalidEnd: true)
        field?.value = ""
        valueInput?.value = ""
      case .invalidBoth:
        setError("Enter valid start and end numbers.", invalidStart: true, invalidEnd: true)
        field?.value = ""
        valueInput?.value = ""
      case .inverted:
        setError("Start must not exceed end.", invalidStart: true, invalidEnd: true)
        field?.value = ""
        valueInput?.value = ""
      }
      valueInput?.dispatchEvent(.input)
      valueInput?.dispatchEvent(.change)
    }
  }

  public class NumberRangeInputHydration: @unchecked Sendable {
    public static nonisolated(unsafe) var instance: NumberRangeInputHydration?
    private static nonisolated(unsafe) var submitValidationBound = false
    private var instances: [NumberRangeInputInstance] = []

    /// Registers one delegated `.submit` listener preventing form submission
    /// when a combined numeric range is malformed or inverted.
    fileprivate static func ensureSubmitValidation() {
      guard !submitValidationBound else { return }
      submitValidationBound = true
      _ = document.addEventListener(
        .submit,
        { event in
          guard !event.defaultPrevented,
            let form = event.target, stringEquals(form.tagName, "FORM"),
            let hydration = instance
          else { return }
          hydration.pruneDisconnectedInstances()
          var blocked = false
          for range in hydration.instances {
            if !range.validateForSubmit(form: form) {
              blocked = true
              break
            }
          }
          if blocked {
            event.preventDefault()
            event.stopPropagation()
          }
        },
        capture: true)
    }

    /// Synchronizes disabled state across visible controls and the named hidden value input.
    public static func setDisabled(_ disabled: Bool, in root: DOM.Element) {
      if let instance {
        for control in instance.instances where control.isInside(root) {
          control.setDisabled(disabled)
        }
      }
      setUnhydratedFilterControlsDisabled(
        disabled, in: root, viewClass: "number-range-input-view",
        controls: """
          .number-range-input-value, .number-range-input-field .text-input-input,
          .number-range-input-start .text-input-input, .number-range-input-end .text-input-input
          """)
    }

    public init() {
      for root in document.querySelectorAll(".number-range-input-view") {
        hydrate(element: root)
      }
    }

    private func pruneDisconnectedInstances() {
      var kept: [NumberRangeInputInstance] = []
      kept.reserveCapacity(instances.count)
      for input in instances {
        if input.shouldPrune() {
          input.dispose()
        } else {
          kept.append(input)
        }
      }
      instances = kept
      NumberRangeInputInstance.pruneDisconnected()
    }

    public static func hydrateIfPresent() {
      instance?.pruneDisconnectedInstances()
      guard document.querySelector(".number-range-input-view") != nil else { return }
      if let instance {
        for root in document.querySelectorAll(".number-range-input-view") {
          instance.hydrate(element: root)
        }
      } else {
        instance = NumberRangeInputHydration()
      }
    }

    private init(binding: Bool) {}

    public static func shared() -> NumberRangeInputHydration {
      if let instance { return instance }
      let created = NumberRangeInputHydration(binding: false)
      instance = created
      return created
    }

    /// Binds one input; one already bound is left as it is.
    public func hydrate(element: DOM.Element) {
      if let _ = element.getAttribute(data("hydrated")) { return }
      pruneDisconnectedInstances()
      instances.append(NumberRangeInputInstance(root: element))
    }

    /// Disposes any number range input instances at or inside `root` (and prunes
    /// already disconnected instances) before `root` is removed from the DOM.
    public static func dispose(in root: DOM.Element) {
      if let hydration = instance {
        var kept: [NumberRangeInputInstance] = []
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
      NumberRangeInputInstance.disposeOpened(in: root)
    }
  }

  public enum NumberRangeInputFactory {
    public static func createElement(
      id: String,
      name: String,
      value: String = "",
      label: String = "",
      ariaLabel: String? = nil,
      fullWidth: Bool = true,
      class: String = "",
      hydrator: NumberRangeInputHydration? = nil
    ) -> DOM.Element {
      let view = NumberRangeInputView(
        id: id,
        name: name,
        value: value,
        label: label,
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
