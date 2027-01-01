import CSSBuilder
import CSSOMBuilder
import DesignTokens
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import WebTypes

// SearchInputView is available in both SERVER and CLIENT, as DropdownView
// is, which draws one: build() must stay embedded-safe (stringIsEmpty, and a
// switch on the String-raw status, never ==).

/// A SearchInput allows users to enter and submit a search query.
///
/// Its size is ButtonView's scale (`ButtonView.ButtonSize`), so a box sits
/// level with the controls beside it: its inset is that size's `padding`
/// on every side (8 or 12) and its height that size's `minSize` (40 or
/// 48). Its text is 16px (user, 2026-10-08): smaller text in a field makes
/// iOS Safari zoom the page as it is focused. Its icons, beside that text,
/// are 16 (the text's size). Under the phone step a large box drops to
/// medium height (40, keeping 12px inline inset and 16px text, as every
/// field under `ButtonView.phoneStepFieldCSS`), and a medium box drops to
/// small, 32 with 14px text and icons, as the controls beside it (user,
/// 2026-10-12).
public struct SearchInputView: HTMLContent {
  let modelValue: String
  let size: ButtonView.ButtonSize
  let ariaLabel: String?
  let useButton: Bool
  let clearable: Bool
  let buttonLabel: String
  let searchIcon: Bool
  let disabled: Bool
  let status: ValidationStatus
  let placeholder: String
  /// A trailing control embedded inside the inline-end edge of the search box
  /// (e.g., a roster diff filter toggle). Empty for none. When its child is
  /// `[hidden]`, the input keeps its full width and edge-fade inset.
  let endControl: [DOM.Node]
  let `class`: String
  let standalone: Bool
  /// Extra attributes on the `<input>` itself (e.g. combobox ARIA wiring when
  /// embedded inside `DropdownView`).
  let inputAttributes: [(String, String)]

  public enum ValidationStatus: String, Sendable {
    case `default`
    case error
  }

  public init(
    modelValue: String = "",
    size: ButtonView.ButtonSize = .large,
    useButton: Bool = false,
    clearable: Bool = false,
    buttonLabel: String = "",
    searchIcon: Bool = false,
    disabled: Bool = false,
    status: ValidationStatus = .default,
    placeholder: String = "",
    ariaLabel: String? = nil,
    endControl: [DOM.Node] = [],
    class: String = "",
    standalone: Bool = true,
    inputAttributes: [(String, String)] = []
  ) {
    self.modelValue = modelValue
    self.size = size
    self.ariaLabel = ariaLabel
    self.useButton = useButton
    self.clearable = clearable
    self.buttonLabel = stringIsEmpty(buttonLabel) ? "Search" : buttonLabel
    self.searchIcon = searchIcon
    self.disabled = disabled
    self.status = status
    self.placeholder = placeholder
    self.endControl = endControl
    self.`class` = `class`
    self.standalone = standalone
    self.inputAttributes = inputAttributes
  }

  public func build() -> DOM.Node {
    // Beside the text: its 22px line, at every size.
    let iconSize = lineHeightSmall22
    // The box's measures, set per size on the root (`data-size`).
    let side: CSS.Length = `var`("--search-input-padding")
    // An embedded trailing control (32px small circle on desktop, stepping to
    // 24px mini on narrow phones), tucked concentrically inside the box:
    // 8px outer / 7px inner on a large box (48px desktop / 32px circle, and
    // 40px narrow phone / 24px circle), 4px outer / 3px inner on a medium box
    // (40px desktop / 32px circle, and 32px narrow phone / 24px circle).
    let endInset: CSS.Length = `var`("--search-input-end-inset")
    let endControlSize: CSS.Length = `var`("--search-input-end-control-size")
    let endRoom = endInset + endControlSize + spacing8
    // A control's room: its icon and its 4px padding at either side; the
    // controls 8px apart.
    let step = iconSize + spacing4 + spacing4 + spacing8
    let isError: Bool
    switch status {
    case .error: isError = true
    case .default: isError = false
    }
    let stateClass = "\(useButton ? "search-input-has-button " : "")\(clearable || searchIcon ? "search-input-has-controls " : "")\(isError ? "search-input-error" : "")"
    let rootClass = stringIsEmpty(`class`)
      ? "search-input-view \(stateClass)"
      : "search-input-view \(stateClass) \(`class`)"

    var searchInputEl = input()
      .type(.search)
      .class("search-input")
      .value(modelValue)
      .placeholder(placeholder)
      .ariaLabel(ariaLabel ?? (stringIsEmpty(placeholder) ? "Search" : placeholder))
      .disabled(disabled)
      .ariaInvalid(isError)
      // A long query fades at rest (`edgeFadeView(control:input:)`).
      .data("edge-fade-view", true)
    if standalone {
      searchInputEl = searchInputEl.name("search")
    }
    for (attrName, attrValue) in inputAttributes {
      searchInputEl = searchInputEl.addingAttribute(attrName, attrValue)
    }

    return div {
      div {
        searchInputEl

        if clearable {
          // Clear button
          button {
            IconView(
              icon: { size in DeleteIconView(size: size) },
              size: iconSize
            )
          }
          .type(.button)
          .class("search-input-clear-button")
          .ariaLabel("Clear search")
          .disabled(disabled || stringIsEmpty(modelValue))

          // View details icon (positioned to the left of clear button)
          span {
            IconView(
              icon: { size in LayoutListIconView(size: size) },
              size: iconSize
            )
          }
          .class("search-input-details-icon")
          .ariaHidden(true)
        }

        if searchIcon {
          button {
            SearchIconView(size: iconSize)
          }
          .type(.submit)
          .class("search-input-search-icon")
          .ariaLabel("Search")
          .disabled(disabled)
        }

        if !endControl.isEmpty {
          span { endControl }
            .class("search-input-end-control")
        }
      }
      .class("search-input-wrapper")

      if useButton {
        button { buttonLabel }
          .type(.submit)
          .class("search-input-button")
          .disabled(disabled)
      }
    }
    .class(rootClass)
    // False when the view that holds the box drives its keys and value
    // itself (DropdownView): SearchInputHydration leaves it alone, so its
    // Enter, Escape and arrows reach the holder's own listeners.
    .data("standalone", standalone)
    .data("size", size.rawValue)
    .style {
      selector("&") {
        display(.flex)
        alignItems(.center)
        position(.relative)
        width(perc(100))
        gap(spacing8)
      }
      // ButtonView's scale: one inset on every side, 8 or 12, on the 22px
      // line, so a box is 40 or 48 as the buttons beside it.
      selector("&[data-size='medium']") {
        customProperty("--search-input-padding", ButtonView.ButtonSize.medium.padding.value)
        customProperty("--search-input-end-inset", spacing4.value)
        customProperty("--search-input-end-control-size", ButtonView.ButtonSize.small.minSize.value)
      }
      selector("&[data-size='large']") {
        customProperty("--search-input-padding", ButtonView.ButtonSize.large.padding.value)
        customProperty("--search-input-end-inset", spacing8.value)
        customProperty("--search-input-end-control-size", ButtonView.ButtonSize.small.minSize.value)
      }
      selector("&.search-input-has-button") { flexGrow(1) }
      selector("&:not(.search-input-has-button)") { flex(1) }
      // The box the input is drawn in, and its fades at rest: the input's
      // ground, and its border and padding at each side (EdgeFadeView.swift).
      descendant(".search-input-wrapper") {
        position(.relative)
        display(.flex)
        alignItems(.center)
        customProperty("--edge-fade-ground", backgroundColorBase)
        customProperty("--edge-fade-inset-start", (borderWidthBase + side).value)
        customProperty("--edge-fade-inset-end", (borderWidthBase + side).value)
      }
      // Room at the end for the clear button and the icons, only when
      // they are drawn: a bare box pads its end as its start.
      selector("&.search-input-has-controls .search-input-wrapper") {
        customProperty("--edge-fade-inset-end", (borderWidthBase + side + step + step + step).value)
      }
      selector("& .search-input-wrapper:has(> .search-input-end-control > :not([hidden]))") {
        customProperty("--edge-fade-inset-end", endRoom.value)
      }
      selector("&.search-input-has-controls .search-input-wrapper:has(> .search-input-end-control > :not([hidden]))") {
        customProperty("--edge-fade-inset-end", (endRoom + step + step + step).value)
      }
      selector("& .search-input-wrapper:has(> .search-input:disabled)") {
        customProperty("--edge-fade-ground", backgroundColorDisabled)
      }
      edgeFadeView(control: "& .search-input-wrapper", input: ".search-input")
      selector("&.search-input-has-button .search-input-wrapper") { flexGrow(1) }
      selector("&:not(.search-input-has-button) .search-input-wrapper") { width(perc(100)) }
      descendant(".search-input") {
        width(perc(100))
        padding(side)
        fontFamily(typographyFontSans)
        fontSize(fontSizeMedium16)
        lineHeight(lineHeightSmall22)
        color(colorBase)
        backgroundColor(backgroundColorBase)
        // Base, not subtle: the field reads as a field at rest, which is
        // what a hover border was being used to say late.
        border(borderWidthBase, .solid, borderColorBase)
        borderRadius(borderRadiusBase)
        transition(transitionPropertyBase, transitionDurationBase, transitionTimingFunctionSystem)
        boxSizing(.borderBox)
      }
      selector("&.search-input-has-controls .search-input") { paddingInlineEnd(side + step + step + step) }
      selector("& .search-input-wrapper:has(> .search-input-end-control > :not([hidden])) > .search-input") {
        paddingInlineEnd(endRoom - borderWidthBase)
      }
      selector("&.search-input-has-controls .search-input-wrapper:has(> .search-input-end-control > :not([hidden])) > .search-input") {
        paddingInlineEnd(endRoom - borderWidthBase + step + step + step)
      }
      selector("&.search-input-error .search-input") { borderColor(borderColorRed) }
      selector("& .search-input::-webkit-search-cancel-button") { display(.none).important() }
      selector("& .search-input::placeholder") {
        color(colorPlaceholder).important()
        customProperty("-webkit-text-fill-color", colorPlaceholder).important()
        opacity(1).important()
      }
      descendant(".search-input:focus") {
        outline(borderWidthBase, .solid, borderColorBlue).important()
        outlineOffset(px(-2)).important()
        borderColor(borderColorBlue).important()
      }
      // Its value in the base color on the disabled ground, as every
      // disabled field's.
      descendant(".search-input:disabled") {
        backgroundColor(backgroundColorDisabled).important()
        color(colorBase).important()
        customProperty("-webkit-text-fill-color", colorBase).important()
        borderColor(borderColorDisabled).important()
        cursor(cursorNotAllowed).important()
      }
      descendant(".search-input-details-icon") {
        position(.absolute)
        insetInlineEnd(side + step)
        top(perc(50))
        transform(translateY(perc(-50)))
        padding(spacing4)
        color(colorSubtle)
        display(.flex)
        alignItems(.center)
      }
      descendant(".search-input-clear-button") {
        position(.absolute)
        insetInlineEnd(side + step + step)
        top(perc(50))
        transform(translateY(perc(-50)))
        padding(spacing4)
        backgroundColor(.transparent)
        border(.none)
        borderRadius(borderRadiusBase)
        cursor(cursorBaseHover)
        color(colorDisabled)
        display(.flex)
        alignItems(.center)
        justifyContent(.center)
        transition(transitionPropertyBase, transitionDurationBase, transitionTimingFunctionSystem)
      }
      selector("& .search-input-clear-button:hover:not(:disabled)") {
        color(colorBlue).important()
        cursor(cursorBaseHover).important()
      }
      selector("& .search-input-clear-button:hover:not(:disabled) .icon-view") {
        color(colorBlue).important()
      }
      selector("& .search-input-clear-button:active:not(:disabled)") { color(colorBase).important() }
      descendant(".search-input-clear-button:focus") {
        outline(borderWidthBase, .solid, outlineColorBlueFocus).important()
        outlineOffset(px(4)).important()
      }
      descendant(".search-input-clear-button:disabled") {
        opacity(opacityIconBaseDisabled).important()
        color(colorDisabled).important()
        cursor(.default).important()
      }
      selector("& .search-input-clear-button:disabled .icon-view", "& .search-input-clear-button:disabled .icon-view:hover") {
        color(colorDisabled).important()
      }
      descendant(".search-input-search-icon") {
        position(.absolute)
        insetInlineEnd(side)
        top(perc(50))
        transform(translateY(perc(-50)))
        background(.transparent)
        border(.none)
        color(colorSubtle)
        cursor(cursorBaseHover)
        padding(spacing4)
        display(.flex)
        alignItems(.center)
        justifyContent(.center)
        zIndex(zIndexStacking1)
      }
      descendant(".search-input-end-control") {
        position(.absolute)
        insetInlineEnd(endInset)
        top(perc(50))
        transform(translateY(perc(-50)))
        display(.inlineFlex)
        alignItems(.center)
        justifyContent(.center)
        zIndex(zIndexStacking1)
      }
      selector("& .search-input-end-control:not(:has(> :not([hidden])))") {
        display(.none)
      }
      selector("& .search-input-wrapper:has(> .search-input-end-control > :not([hidden])) > .search-input-search-icon") {
        insetInlineEnd(endRoom)
      }
      selector("& .search-input-wrapper:has(> .search-input-end-control > :not([hidden])) > .search-input-details-icon") {
        insetInlineEnd(endRoom + step)
      }
      selector("& .search-input-wrapper:has(> .search-input-end-control > :not([hidden])) > .search-input-clear-button") {
        insetInlineEnd(endRoom + step + step)
      }
      // As tall as the field beside it.
      descendant(".search-input-button") {
        alignSelf(.stretch)
        boxSizing(.borderBox)
        padding(side)
        fontFamily(typographyFontSans)
        fontSize(fontSizeMedium16)
        fontWeight(fontWeightSemiBold)
        lineHeight(lineHeightSmall22)
        color(colorBlue)
        backgroundColor(.transparent)
        border(borderWidthBase, .solid, borderColorBlue)
        borderRadius(borderRadiusBase)
        cursor(cursorBaseHover)
        transition(transitionPropertyBase, transitionDurationBase, transitionTimingFunctionSystem)
        whiteSpace(.nowrap)
      }
      descendant(".search-input-button:disabled") {
        color(colorDisabled)
        borderColor(borderColorDisabled)
        cursor(cursorNotAllowed)
      }
      selector("& .search-input-button:hover:not(:disabled)") { backgroundColor(backgroundColorBlueSubtle).important() }
      selector("& .search-input-button:active:not(:disabled)") {
        backgroundColor(backgroundColorBlueActive).important()
        color(colorInverted).important()
        borderColor(borderColorBlueActive).important()
      }
      selector("& .search-input-button:focus:not(:disabled)") {
        outline(borderWidthThick, .solid, borderColorBlue).important()
        outlineOffset(px(1)).important()
      }
      // Option B (`ButtonView.phoneStep`): on a narrow phone (<480px), a large
      // box drops to medium height (40, keeping 12px inline inset and 16px
      // text, matching `ButtonView.phoneStepFieldCSS` so an embedded mini 24px
      // circle keeps the exact same 8px outer / 7px inner concentric inset as
      // desktop's 48px / 32px), and a medium box drops to small (32, inset 4,
      // 14px text, as the controls and pager beside it—iOS Safari focus zoom
      // accepted for small fields, user 2026-10-12).
      media(maxWidth(maxWidthBreakpointPhoneNarrow)) {
        selector("\(ButtonView.phoneStep) &[data-size='medium']") {
          customProperty("--search-input-padding", ButtonView.smallPadding.value).important()
          customProperty("--search-input-end-control-size", ButtonView.miniMinSize.value).important()
        }
        selector("\(ButtonView.phoneStep) &[data-size='large']") {
          customProperty("--search-input-end-control-size", ButtonView.miniMinSize.value).important()
        }
        selector("\(ButtonView.phoneStep) &[data-size='large'] .search-input") {
          paddingBlock(ButtonView.ButtonSize.medium.padding).important()
        }
        selector("\(ButtonView.phoneStep) &[data-size='large'] .search-input-button") {
          padding(ButtonView.ButtonSize.medium.padding).important()
        }
        selector(
          "\(ButtonView.phoneStep) &[data-size='medium'] .search-input",
          "\(ButtonView.phoneStep) &[data-size='medium'] .search-input-button"
        ) {
          fontSize(fontSizeSmall14).important()
        }
      }
    }
  }
}

#if CLIENT
  import DesignTokens
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import WebAPIs
  import WebTypes

  private class SearchInputInstance: @unchecked Sendable {
    private var searchInputElement: DOM.Element
    private var inputElement: DOM.Element?
    private var clearButton: DOM.Element?
    private var searchIconButton: DOM.Element?
    private var submitButton: DOM.Element?
    private var disabledObserverHandle: Int32 = -1

    fileprivate var isConnected: Bool {
      let connected = searchInputElement.isConnected
      if !connected {
        dispose()
      }
      return connected
    }

    init(searchInput: DOM.Element) {
      self.searchInputElement = searchInput
      self.inputElement = searchInput.querySelector(".search-input")
      self.clearButton = searchInput.querySelector(".search-input-clear-button")
      self.searchIconButton = searchInput.querySelector(".search-input-search-icon")
      self.submitButton = searchInput.querySelector(".search-input-button")

      bindEvents()
      syncDisabledState()
    }

    private func dispose() {
      if disabledObserverHandle >= 0, let input = inputElement {
        input.unobserveMutations(disabledObserverHandle)
        disabledObserverHandle = -1
      }
    }

    private func isInputDisabled() -> Bool {
      guard let input = inputElement else { return true }
      return input.hasAttribute("disabled")
    }

    private func syncDisabledState() {
      guard let input = inputElement else { return }
      let inputDisabled = isInputDisabled()
      let value = (input as? HTML.HTMLInputElement)?.value ?? ""
      clearButton?.setDisabled(inputDisabled || stringIsEmpty(value))
      searchIconButton?.setDisabled(inputDisabled)
      submitButton?.setDisabled(inputDisabled)
    }

    private func bindEvents() {
      if let input = inputElement {
        _ = input.addEventListener(.input) { [self] _ in
          self.handleInput()
        }

        _ = input.addEventListener(.keydown) { [self] (event: Event) in
          let key = event.key
          self.handleKeydown(key: key, event: event)
        }

        disabledObserverHandle = input.observeMutations(
          attributes: true,
          attributeFilter: ["disabled"]
        ) { [self] in
          self.syncDisabledState()
        }
      }

      if let clear = clearButton {
        _ = clear.addEventListener(.click) { [self] (event: Event) in
          event.preventDefault()
          guard !self.isInputDisabled() else { return }
          self.clearInput()
        }
      }

      if let searchIcon = searchIconButton {
        _ = searchIcon.addEventListener(.click) { [self] (event: Event) in
          event.preventDefault()
          event.stopPropagation()
          guard !self.isInputDisabled() else { return }
          self.handleSubmit()
        }
      }

      if let submit = submitButton {
        _ = submit.addEventListener(.click) { [self] (event: Event) in
          event.preventDefault()
          event.stopPropagation()
          guard !self.isInputDisabled() else { return }
          self.handleSubmit()
        }
      }

      _ = searchInputElement.addEventListener("search-reset") { [self] (event: Event) in
        let detail = jsonStringLiteral(event.detail) ?? event.detail
        self.resetInput(blur: stringEquals(detail, "blur"))
      }
    }

    private func handleInput() {
      guard let input = inputElement else { return }
      syncDisabledState()
      guard !isInputDisabled() else { return }
      let value: String
      if let inputElement = input as? HTML.HTMLInputElement {
        value = inputElement.value
      } else {
        value = ""
      }

      // Emit input event
      let event = CustomEvent(type: "update:modelValue", detail: value)
      searchInputElement.dispatchEvent(event)
    }

    private func handleKeydown(key: String, event: Event) {
      guard !isInputDisabled() else { return }
      if stringEquals(key, "Escape") || stringEquals(key, "Esc") {
        clearInput()
        searchInputElement.dispatchEvent(CustomEvent(type: "escape-key", detail: ""))
      } else if stringEquals(key, "Enter") {
        event.preventDefault()
        event.stopPropagation()
        handleSubmit()
      } else if stringEquals(key, "ArrowDown") {
        // Prevent cursor movement in input
        event.preventDefault()
        // Forward navigation keys to parent typeahead
        let customEvent = CustomEvent(type: "arrow-down", detail: key)
        searchInputElement.dispatchEvent(customEvent)
      } else if stringEquals(key, "ArrowUp") {
        // Prevent cursor movement in input
        event.preventDefault()
        // Forward navigation keys to parent typeahead
        let customEvent = CustomEvent(type: "arrow-up", detail: key)
        searchInputElement.dispatchEvent(customEvent)
      }
    }

    private func clearInput() {
      guard let input = inputElement, !isInputDisabled() else { return }
      (input as? HTML.HTMLInputElement)?.value = ""
      input.focus()
      // Dispatch a single bubbling input event so the registered listener emits
      // `update:modelValue` once alongside sibling input listeners.
      input.dispatchEvent(CustomEvent(type: "input", detail: "", bubbles: true))
    }

    private func resetInput(blur: Bool) {
      guard let input = inputElement else { return }
      (input as? HTML.HTMLInputElement)?.value = ""
      syncDisabledState()
      if blur {
        input.blur()
      }
      let event = CustomEvent(type: "update:modelValue", detail: "")
      searchInputElement.dispatchEvent(event)
    }

    private func handleSubmit() {
      guard let input = inputElement, !isInputDisabled() else { return }
      let value: String
      if let inputElement = input as? HTML.HTMLInputElement {
        value = inputElement.value
      } else {
        value = ""
      }

      let event = CustomEvent(type: "submit-click", detail: value)
      searchInputElement.dispatchEvent(event)
    }
  }

  public class SearchInputHydration: @unchecked Sendable {
    public static nonisolated(unsafe) var instance: SearchInputHydration?
    private var instances: [SearchInputInstance] = []

    public init() {
      hydrateAllSearchInputs()
    }

    public static func hydrateIfPresent() {
      guard document.querySelector(".search-input-view[data-standalone='true']") != nil else { return }
      if let instance {
        instance.hydrateAllSearchInputs()
      } else {
        instance = SearchInputHydration()
      }
    }

    private func hydrateAllSearchInputs() {
      instances.removeAll { !$0.isConnected }
      let allSearchInputs = document.querySelectorAll(".search-input-view[data-standalone='true']")

      for searchInput in allSearchInputs {
        guard !searchInput.hasAttribute("data-search-input-hydrated") else { continue }
        searchInput.setAttribute(data("search-input-hydrated"), "true")
        let instance = SearchInputInstance(searchInput: searchInput)
        instances.append(instance)
      }
    }
  }
#endif
