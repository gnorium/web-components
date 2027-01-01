#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import Foundation
  import DOMBuilder
  import HTMLBuilder
  import WebTypes

  /// A select input with a dropdown menu of predefined, selectable options.
  public struct SelectView: HTMLContent {
    let id: String
    let name: String
    let menuItems: [MenuItemView.MenuItemData]
    let menuGroups: [MenuView.MenuGroupData]
    let selectedValue: String?
    let defaultLabel: String
    let defaultIcon: String?
    let disabled: Bool
    let status: ValidationStatus
    let visibleItemLimit: Int?
    let submitFormOnChange: Bool
    let `class`: String
    let fullWidth: Bool
    let ariaLabelledby: String?
    let ariaDescribedby: String?
    let ariaRequired: Bool

    public enum ValidationStatus: String, Sendable {
      case `default`
      case error
    }

    public init(
      id: String,
      name: String,
      menuItems: [MenuItemView.MenuItemData] = [],
      menuGroups: [MenuView.MenuGroupData] = [],
      selectedValue: String? = nil,
      defaultLabel: String = "",
      defaultIcon: String? = nil,
      disabled: Bool = false,
      status: ValidationStatus = .default,
      visibleItemLimit: Int? = nil,
      submitFormOnChange: Bool = false,
      class: String = "",
      fullWidth: Bool = true,
      ariaLabelledby: String? = nil,
      ariaDescribedby: String? = nil,
      ariaRequired: Bool = false
    ) {
      self.id = id
      self.name = name
      self.menuItems = menuItems
      self.menuGroups = menuGroups
      self.selectedValue = selectedValue
      self.defaultLabel = defaultLabel
      self.defaultIcon = defaultIcon
      self.disabled = disabled
      self.status = status
      self.visibleItemLimit = visibleItemLimit
      self.submitFormOnChange = submitFormOnChange
      self.`class` = `class`
      self.fullWidth = fullWidth
      self.ariaLabelledby = ariaLabelledby
      self.ariaDescribedby = ariaDescribedby
      self.ariaRequired = ariaRequired
    }

    public func build() -> DOM.Node {
      let selectedItem =
        menuItems.first(where: { $0.value == selectedValue })
        ?? menuGroups.flatMap(\.items).first(where: { $0.value == selectedValue })

      let selectedLabel: String? = selectedItem.flatMap { item in
        if let label = item.label, !label.isEmpty { return label }
        if !item.value.isEmpty { return item.value }
        return nil
      }
      let displayLabel = selectedLabel ?? defaultLabel
      let displayIcon = selectedItem?.icon ?? defaultIcon
      let hasSelection = selectedValue != nil && !(selectedValue!.isEmpty && selectedLabel == nil)
      let widthClass = fullWidth ? "select-full-width" : "select-compact"
      let stateClass = "\(widthClass)\(disabled ? " select-disabled" : "")\(status == .error ? " select-error" : "")"
      let selectClass = `class`.isEmpty ? "select-view \(stateClass)" : "select-view \(stateClass) \(`class`)"
      let listboxID = id.isEmpty ? nil : "\(id)-listbox"

      var selectHandle = div {
        if let icon = displayIcon {
          span { icon }
            .class("select-icon")
            .ariaHidden(true)
        }

        span { displayLabel }
          .class("select-label")
          .data("edge-fade-view", "expand")
          .data("selected", hasSelection)

        AnimatedUpDownChevronView(
          id: "\(id)-chevron",
          expanded: false,
          // At the box's end, apart from the value's text: the line's
          // height, as a dropdown's chevron is (user, 2026-11-09).
          size: lineHeightSmall22,
          class: "select-indicator"
        )
      }
      .class("select-handle")
      .id(id)
      .role(.combobox)
      .ariaExpanded(false)
      .ariaHaspopup(.listbox)
      .ariaDisabled(disabled)
      .data("name", name)

      if let listboxID {
        selectHandle = selectHandle.ariaControls(listboxID)
      }
      if let ariaLabelledby, !ariaLabelledby.isEmpty {
        selectHandle = selectHandle.ariaLabelledby(ariaLabelledby)
      }
      if let ariaDescribedby, !ariaDescribedby.isEmpty {
        selectHandle = selectHandle.ariaDescribedby(ariaDescribedby)
      }
      if ariaRequired {
        selectHandle = selectHandle.addingAttribute("aria-required", "true")
      }

      if !disabled {
        selectHandle = selectHandle.tabindex(0)
      }

      if !defaultLabel.isEmpty {
        selectHandle = selectHandle.data("default-label", defaultLabel)
      }

      if let value = selectedValue {
        selectHandle = selectHandle.data("value", value)
      }

      var root = div {
        selectHandle

        MenuView(
          menuItems: menuItems,
          menuGroups: menuGroups,
          selected: selectedValue != nil ? [selectedValue!] : [],
          expanded: false,
          visibleItemLimit: visibleItemLimit,
          class: "select-menu",
          listID: listboxID,
          ariaLabelledby: ariaLabelledby
        )

        input()
          .type(.hidden)
          .name(name)
          .value(selectedValue ?? "")
          .disabled(disabled)
          .class("select-hidden-input")
      }
      .class(selectClass)
      .style {
        selector("&") {
          position(.relative)
        }
        selector("&.select-full-width") {
          display(.block)
          width(perc(100))
        }
        selector("&.select-compact") {
          display(.inlineBlock)
          minWidth(size256)
        }
        descendant(".select-handle") {
          display(.flex)
          alignItems(.center)
          justifyContent(.spaceBetween)
          gap(spacing8)
          // A field's inset: 12 inside the border on every side.
          padding(spacing12)
          backgroundColor(backgroundColorBase)
          border(borderWidthBase, .solid, borderColorInputBinary)
          borderRadius(borderRadiusBase)
          color(colorBase)
          fontFamily(typographyFontSans)
          fontSize(fontSizeMedium16)
          lineHeight(lineHeightSmall22)
          cursor(cursorBase)
          transition(transitionPropertyBase, transitionDurationBase, transitionTimingFunctionSystem)
          userSelect(.none)
        }
        selector("&.select-disabled .select-handle") {
          backgroundColor(backgroundColorDisabled)
          borderColor(borderColorDisabled)
          color(colorBase)
          cursor(cursorNotAllowed)
        }
        selector("&.select-error .select-handle", "& .select-handle[aria-invalid='true']") {
          borderColor(borderColorRed)
        }
        selector("&[data-status='error'].select-full-width") {
          display(.flex)
          flexDirection(.column)
          gap(spacing4)
        }
        selector("&[data-status='error'].select-compact") {
          display(.inlineFlex)
          flexDirection(.column)
          gap(spacing4)
        }
        descendant(".select-required-error") {
          margin(0)
          fontFamily(typographyFontSans)
          fontSize(fontSizeMedium16)
          lineHeight(lineHeightSmall22)
          color(colorRed)
        }
        selector("&:not(.select-disabled) .select-handle:hover") {
          borderColor(borderColorInputBinaryHover).important()
        }
        descendant(".select-handle:focus") {
          borderColor(borderColorBlueFocus).important()
          outline(borderWidthBase, .solid, borderColorBlueFocus).important()
          outlineOffset(px(0)).important()
        }
        ButtonView.phoneStepFieldCSS(".select-handle")
        descendant(".select-label") {
          display(.flex)
          alignItems(.center)
          gap(spacing8)
          flex(1)
        }
        edgeFadeView("& .select-label")
        descendant(".select-label[data-selected='false']") {
          color(colorPlaceholder).important()
        }
        descendant(".select-icon") {
          display(.inlineFlex)
          alignItems(.center)
          justifyContent(.center)
          flexShrink(0)
          // Beside the label: its 22px line.
          width(lineHeightSmall22)
          height(lineHeightSmall22)
        }
        descendant(".select-menu[data-expanded='true']") { display(.flex) }
      }

      if ariaRequired {
        root = root.data("required", "true")
      }
      if submitFormOnChange {
        root = root.data("submit-form-on-change", "true")
      }

      return root
    }
  }
#endif

#if CLIENT
  import DesignTokens
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import WebAPIs
  import WebTypes

  private class SelectInstance: @unchecked Sendable {
    private var select: DOM.Element
    private var handle: DOM.Element?
    private var menu: DOM.Element?
    private var chevron: AnimatedUpDownChevronInstance?
    private var isOpen: Bool = false
    private var blurTimer: Int32 = 0
    private var requiredErrorID: String = ""
    private var defaultLabel: String = ""
    private var validation: (form: DOM.Element, listener: Int32)?

    var isConnected: Bool { select.isConnected }

    init(select: DOM.Element) {
      self.select = select

      handle = select.querySelector(".select-handle")
      menu = select.querySelector(".menu-view")
      if let h = handle {
        chevron = AnimatedUpDownChevronInstance(element: h)
        if let explicitDefault = h.getAttribute(data("default-label")) {
          defaultLabel = explicitDefault
        } else if let labelEl = select.querySelector(".select-label"),
          stringEquals(labelEl.getAttribute(data("selected")) ?? "", "false")
        {
          defaultLabel = labelEl.textContent
        }
      }

      bindEvents()
    }

    private func bindEvents() {
      guard let handle else { return }

      // Handle click - toggle menu
      _ = handle.addEventListener(.click) { [self] _ in
        guard let ariaDisabled = handle.getAttribute(.ariaDisabled),
          !stringEquals(ariaDisabled, "true")
        else { return }

        if self.isOpen {
          self.closeMenu()
        } else {
          self.openMenu()
        }
      }

      // Handle keyboard navigation
      _ = handle.addEventListener(.keydown) { [self] (event: Event) in
        self.handleKeydown(event)
      }

      // Keep focus on the handle while pressing a menu option so slow clicks
      // never lose the menu before mouseup/click fires; close on real focusout
      // leaving the select or outside mousedown.
      if let menu {
        _ = menu.addEventListener(.mousedown) { event in
          event.preventDefault()
        }
      }
      _ = handle.addEventListener(.blur) { [self] _ in
        if self.blurTimer != 0 {
          clearTimeout(self.blurTimer)
          self.blurTimer = 0
        }
        self.blurTimer = setTimeout(0) { [self] in
          self.blurTimer = 0
          if let active = document.activeElement, self.select.contains(active) { return }
          self.closeMenu()
        }
      }
      Self.listenOutside()

      // Listen for menu-item-select and keyboard navigation events from MenuView
      if let menu = menu {
        _ = menu.addEventListener("menu-item-select") { [self] event in
          let value = event.detail
          self.selectValue(value)
        }
        _ = menu.addEventListener("menu-item-keyboard-nav") { [self] event in
          let optionID = event.detail
          if self.isOpen && !stringIsEmpty(optionID) {
            self.handle?.setAttribute("aria-activedescendant", optionID)
          }
        }
      }

      bindRequiredValidation()
    }

    private func bindRequiredValidation() {
      guard let handle else { return }
      let isRequired =
        stringEquals(handle.getAttribute("aria-required") ?? "", "true")
        || stringEquals(select.getAttribute(data("required")) ?? "", "true")
      guard isRequired,
        !stringEquals(select.getAttribute(data("select-required-bound")) ?? "", "true"),
        let hiddenInput = select.querySelector(".select-hidden-input") as? HTML.HTMLInputElement,
        let form = select.closest("form")
      else { return }
      select.setAttribute(data("select-required-bound"), "true")

      let rawHandleID = handle.getAttribute("id") ?? ""
      let handleID =
        stringIsEmpty(rawHandleID)
        ? stringJoin(["select-", intToString(Int(select.id))], separator: "")
        : rawHandleID
      let errorID = stringJoin([handleID, "-required-error"], separator: "")
      requiredErrorID = errorID

      let listener = form.addEventListener(.submit) { [self] (event: Event) in
        guard !stringEquals(handle.getAttribute("aria-disabled") ?? "", "true") else { return }
        if stringIsEmpty(stringTrim(hiddenInput.value)) {
          let shouldFocus = !event.defaultPrevented
          event.preventDefault()
          self.showRequiredError(errorID: errorID)
          if shouldFocus {
            handle.focus()
          }
        } else {
          self.clearRequiredError(errorID: errorID)
        }
      }
      validation = (form, listener)
    }

    func dispose() {
      if let validation {
        validation.form.removeEventListener(.submit, validation.listener)
        self.validation = nil
      }
      if blurTimer != 0 { clearTimeout(blurTimer); blurTimer = 0 }
      Self.openSelects.removeAll { $0.select.id == select.id }
    }

    private func showRequiredError(errorID: String) {
      guard let handle else { return }
      _ = handle.setAttribute("aria-invalid", "true")
      _ = select.setAttribute("data-status", "error")
      if select.querySelector(".select-required-error") == nil {
        let errorEl = document.createElement("p")
        _ = errorEl.setAttribute("id", errorID)
        _ = errorEl.setAttribute("class", "select-required-error")
        _ = errorEl.setAttribute("role", "alert")
        errorEl.textContent = "Select an option."
        select.appendChild(errorEl)
      }
      if let merged = FieldValidationARIA.mergedDescribedBy([
        handle.getAttribute("aria-describedby"),
        errorID,
      ]) {
        _ = handle.setAttribute("aria-describedby", merged)
      }
    }

    private func clearRequiredError(errorID: String) {
      guard let handle else { return }
      handle.removeAttribute("aria-invalid")
      select.removeAttribute("data-status")
      if let existing = select.querySelector(".select-required-error") {
        existing.remove()
      }
      if let updated = FieldValidationARIA.removingDescribedByToken(
        handle.getAttribute("aria-describedby"),
        token: errorID
      ) {
        _ = handle.setAttribute("aria-describedby", updated)
      } else {
        handle.removeAttribute("aria-describedby")
      }
    }

    private nonisolated(unsafe) static var openSelects: [SelectInstance] = []
    private nonisolated(unsafe) static var listeningOutside = false

    private static func listenOutside() {
      guard !listeningOutside else { return }
      listeningOutside = true
      _ = document.addEventListener(.mousedown) { event in
        guard let target = event.target else { return }
        openSelects.removeAll { !$0.select.isConnected }
        for instance in openSelects where instance.isOpen && !instance.select.contains(target) {
          instance.closeMenu()
        }
      }
    }

    private func openMenu() {
      if blurTimer != 0 {
        clearTimeout(blurTimer)
        blurTimer = 0
      }
      menu?.dataset["expanded"] = "true"
      handle?.setAttribute(.ariaExpanded, "true")
      chevron?.morph(toExpanded: true)
      isOpen = true
      if !Self.openSelects.contains(where: { $0.select.id == select.id }) {
        Self.openSelects.append(self)
      }
    }

    private func closeMenu() {
      if blurTimer != 0 {
        clearTimeout(blurTimer)
        blurTimer = 0
      }
      menu?.dataset["expanded"] = "false"
      handle?.setAttribute(.ariaExpanded, "false")
      handle?.removeAttribute("aria-activedescendant")
      chevron?.morph(toExpanded: false)
      isOpen = false
      Self.openSelects.removeAll { $0.select.id == select.id }
    }

    private func selectValue(_ value: String) {
      guard let handle = handle else { return }

      // Update handle data-value
      handle.dataset["value"] = value

      // Update hidden input for form submission
      if let hiddenInput = select.querySelector(".select-hidden-input") as? HTML.HTMLInputElement {
        hiddenInput.value = value
      }

      // Update label (find selected item from MenuView without CSS selector interpolation)
      var selectedItem: DOM.Element?
      if let menu {
        for item in menu.querySelectorAll(".menu-item-view") {
          if item.hasAttribute("data-value"),
            stringEquals(item.getAttribute("data-value") ?? "", value)
          {
            selectedItem = item
            break
          }
        }
      }
      if let selectedItem {
        if let label = select.querySelector(".select-label") {
          let itemText: String
          if let itemLabel = selectedItem.querySelector(".menu-item-label") {
            itemText = itemLabel.textContent
          } else {
            itemText = ""
          }
          let resolvedText = stringIsEmpty(itemText) ? defaultLabel : itemText
          label.textContent = resolvedText
          label.dataset["selected"] = stringIsEmpty(value) && stringIsEmpty(itemText) ? "false" : "true"
        }

        // Update icon if present, preserving nested SVG icons without wiping them via textContent.
        if let itemIcon = selectedItem.querySelector(".menu-item-icon"),
          let existingIcon = select.querySelector(".select-icon")
        {
          let clones = itemIcon.querySelectorAll(":scope > *").map { $0.cloneNode(deep: true) }
          if !clones.isEmpty {
            existingIcon.replaceChildren(clones)
          } else {
            existingIcon.textContent = itemIcon.textContent
          }
        }
      } else if stringIsEmpty(value), let label = select.querySelector(".select-label") {
        label.textContent = defaultLabel
        label.dataset["selected"] = "false"
      }

      // Dispatch change event (bubbles so ancestor form dirty-trackers observe it)
      let event = CustomEvent(type: "select-change", detail: value, bubbles: true)
      select.dispatchEvent(event)

      if !stringIsEmpty(requiredErrorID) {
        if stringIsEmpty(stringTrim(value)) {
          showRequiredError(errorID: requiredErrorID)
        } else {
          clearRequiredError(errorID: requiredErrorID)
        }
      }

      closeMenu()

      // Submit closest form if requested, preserving constraint validation and submit listeners.
      if stringEquals(select.getAttribute(data("submit-form-on-change")) ?? "", "true") {
        if let form = select.closest("form") as? HTML.HTMLFormElement {
          form.requestSubmit()
        }
      }
    }

    private func handleKeydown(_ event: Event) {
      guard let handle, !stringEquals(handle.getAttribute("aria-disabled") ?? "", "true") else { return }
      let key = event.key

      if stringEquals(key, "ArrowDown") || stringEquals(key, "ArrowUp") {
        event.preventDefault()
        if !isOpen {
          openMenu()
        }
        if let menu { _ = MenuHydration.handleKeydown(in: menu, key: key) }
      } else if stringEquals(key, "Home") || stringEquals(key, "End") {
        if isOpen, let menu {
          event.preventDefault()
          _ = MenuHydration.handleKeydown(in: menu, key: key)
        }
      } else if stringEquals(key, "Enter") {
        event.preventDefault()
        if !isOpen {
          openMenu()
        } else if let menu {
          _ = MenuHydration.handleKeydown(in: menu, key: key)
        }
      } else if stringEquals(key, "Escape") {
        if isOpen {
          event.preventDefault()
          event.stopPropagation()
          closeMenu()
          handle.focus()
        }
      }
    }
  }

  public class SelectHydration: @unchecked Sendable {
    public static nonisolated(unsafe) var instance: SelectHydration?
    private var instances: [SelectInstance] = []

    public init() {
      hydrateAllSelects()
    }

    public static func hydrateIfPresent() {
      pruneDisconnected()
      guard document.querySelector(".select-view") != nil else { return }
      if let instance {
        instance.hydrateAllSelects()
      } else {
        instance = SelectHydration()
      }
    }

    static func pruneDisconnected() {
      func prune(_ select: SelectInstance) -> Bool {
        guard !select.isConnected else { return false }
        select.dispose()
        return true
      }
      instance?.instances.removeAll(where: prune)
      fragments.removeAll(where: prune)
    }

    /// The selects a fragment brought in after the page was hydrated, each
    /// bound once.
    public static func hydrate(in root: DOM.Element) {
      pruneDisconnected()
      for select in root.querySelectorAll(".select-view") {
        guard !select.hasAttribute("data-select-hydrated") else { continue }
        select.setAttribute(data("select-hydrated"), "true")
        fragments.append(SelectInstance(select: select))
      }
    }
    private static nonisolated(unsafe) var fragments: [SelectInstance] = []

    private func hydrateAllSelects() {
      for select in document.querySelectorAll(".select-view") {
        guard !select.hasAttribute("data-select-hydrated") else { continue }
        select.setAttribute(data("select-hydrated"), "true")
        instances.append(SelectInstance(select: select))
      }
    }
  }
#endif
