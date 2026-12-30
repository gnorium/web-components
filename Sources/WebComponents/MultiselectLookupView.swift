#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import Foundation
  import HTMLBuilder
  import WebTypes

  /// A predictive input that allows users to make multiple selections from a menu of options.
  public struct MultiselectLookupView: HTMLContent {
    public typealias Chip = ChipInputView.Chip
    public typealias ValidationStatus = ChipInputView.ValidationStatus

    let id: String
    let name: String
    let menuItems: [MenuItemView.MenuItemData]
    let selectedValues: [String]
    let inputChips: [Chip]
    let inputValue: String
    let placeholder: String
    let separateInput: Bool
    let disabled: Bool
    let readonly: Bool
    let status: ValidationStatus
    let visibleItemLimit: Int?
    let keepInputOnSelection: Bool
    let showNoResults: Bool
    let `class`: String

    public init(
      id: String,
      name: String,
      menuItems: [MenuItemView.MenuItemData] = [],
      selectedValues: [String] = [],
      inputChips: [Chip] = [],
      inputValue: String = "",
      placeholder: String = "",
      separateInput: Bool = false,
      disabled: Bool = false,
      readonly: Bool = false,
      status: ValidationStatus = .default,
      visibleItemLimit: Int? = nil,
      keepInputOnSelection: Bool = false,
      showNoResults: Bool = true,
      class: String = ""
    ) {
      self.id = id
      self.name = name
      self.menuItems = menuItems
      self.selectedValues = selectedValues
      self.inputChips = inputChips
      self.inputValue = inputValue
      self.placeholder = placeholder
      self.separateInput = separateInput
      self.disabled = disabled
      self.readonly = readonly
      self.status = status
      self.visibleItemLimit = visibleItemLimit
      self.keepInputOnSelection = keepInputOnSelection
      self.showNoResults = showNoResults
      self.`class` = `class`
    }

    public func build() -> DOM.Node {
      var view = div {
        ChipInputView(
          id: id,
          name: name,
          chips: inputChips,
          value: inputValue,
          placeholder: placeholder,
          separateInput: separateInput,
          disabled: disabled,
          readonly: readonly,
          status: status,
          class: "multiselect-lookup-chip-input"
        )

        MenuView(
          menuItems: menuItems,
          selected: selectedValues,
          visibleItemLimit: visibleItemLimit,
          multiselect: true,
          showNoResultsSlot: showNoResults,
          class: "multiselect-lookup-menu"
        ) {
          // No results message
          "No results found"
        }
      }
      .class(`class`.isEmpty ? "multiselect-lookup-view" : "multiselect-lookup-view \(`class`)")

      if keepInputOnSelection {
        view = view.data("keep-input-on-selection", "true")
      }

      return
        view
        .style {
          selector("&") {
            position(.relative)
            display(.inlineBlock)
            minWidth(px(256))
          }
        }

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

  private class MultiselectLookupInstance: @unchecked Sendable {
    private var lookup: DOM.Element
    private var chipInput: DOM.Element?
    private var input: HTML.HTMLInputElement?
    private var menu: DOM.Element?
    private var isOpen: Bool = false
    private var keepInputOnSelection: Bool = false
    private var blurTimer: Int32 = 0

    init(lookup: DOM.Element) {
      self.lookup = lookup

      chipInput = lookup.querySelector(".chip-input-view")
      input = chipInput?.querySelector("input.text-input-input") as? HTML.HTMLInputElement
      menu = lookup.querySelector(".menu-view")

      // Get keep input on selection setting
      if let keepSetting = lookup.getAttribute("data-keep-input-on-selection") {
        keepInputOnSelection = stringEquals(keepSetting, "true")
      }

      bindEvents()
    }

    private func bindEvents() {
      guard let input, !input.hasAttribute("disabled"), !input.hasAttribute("readonly") else { return }

      // Input focus - open menu
      _ = input.addEventListener(.focus) { [self] _ in
        self.openMenu()
      }

      // Input blur - close menu (delayed to allow item selection)
      _ = input.addEventListener(.blur) { [self] _ in
        if self.blurTimer != 0 {
          clearTimeout(self.blurTimer)
          self.blurTimer = 0
        }
        self.blurTimer = setTimeout(100) { [self] in
          self.blurTimer = 0
          self.closeMenu()
        }
      }

      // Input typing
      _ = input.addEventListener(.input) { [self] (event: Event) in
        self.openMenu()
        // Dispatch input event for filtering
        let event = CustomEvent(
          type: "multiselect-lookup-input", detail: input.value)
        self.lookup.dispatchEvent(event)
      }

      // Keyboard navigation on input
      _ = input.addEventListener(.keydown) { [self] (event: Event) in
        self.handleInputKeydown(event)
      }

      // Listen for menu-item-select events from MenuView
      if let menu = menu {
        _ = menu.addEventListener(.mousedown) { event in event.preventDefault() }
        _ = menu.addEventListener("menu-item-select") { [self] (event: Event) in
          let value = event.detail
          self.toggleSelection(value)
        }
      }

      // Chip removal (delegated so dynamically added chips work too)
      if let chipInput = chipInput {
        _ = chipInput.addEventListener(.click) { [self] (event: Event) in
          guard let button = event.target?.closest(".chip-button"),
            let chip = button.closest(".chip")
          else { return }
          self.removeChip(chip)
        }
      }
    }

    private func openMenu() {
      if blurTimer != 0 {
        clearTimeout(blurTimer)
        blurTimer = 0
      }
      menu?.dataset["expanded"] = "true"
      isOpen = true
    }

    private func closeMenu() {
      if blurTimer != 0 {
        clearTimeout(blurTimer)
        blurTimer = 0
      }
      menu?.dataset["expanded"] = "false"
      isOpen = false
    }

    func pruneIfDisconnected() -> Bool {
      guard !lookup.isConnected else { return false }
      if blurTimer != 0 { clearTimeout(blurTimer); blurTimer = 0 }
      return true
    }

    private func toggleSelection(_ value: String) {
      // Emit select event (MenuView already handles aria-selected state)
      let event = CustomEvent(type: "multiselect-lookup-select", detail: value)
      lookup.dispatchEvent(event)

      // Clear input unless keepInputOnSelection is true
      if !keepInputOnSelection {
        input?.value = ""
        closeMenu()
      }
    }

    private func removeChip(_ chip: DOM.Element) {
      guard let chipID = chip.getAttribute("data-chip-id") else { return }

      // Emit chip remove event
      let event = CustomEvent(type: "multiselect-lookup-chip-remove", detail: chipID)
      lookup.dispatchEvent(event)
    }

    private func handleInputKeydown(_ event: Event) {
      let key = event.key

      if stringEquals(key, "ArrowDown") || stringEquals(key, "ArrowUp") {
        if !isOpen { openMenu() }
        if let menu, MenuHydration.handleKeydown(in: menu, key: key) { event.preventDefault() }
      } else if stringEquals(key, "Enter"), isOpen, let menu {
        if MenuHydration.handleKeydown(in: menu, key: key) { event.preventDefault() }
      } else if stringEquals(key, "Escape") {
        if isOpen {
          event.preventDefault()
          event.stopPropagation()
          closeMenu()
        }
      } else if stringEquals(key, "Backspace") {
        // If input is empty, focus last live chip
        if let input, stringIsEmpty(input.value),
          let button = chipInput?.querySelectorAll(".chip-button:not(:disabled)").last
        {
          event.preventDefault()
          button.focus()
        }
      }
    }
  }

  public class MultiselectLookupHydration: @unchecked Sendable {
    public static nonisolated(unsafe) var instance: MultiselectLookupHydration?
    private var instances: [MultiselectLookupInstance] = []

    public init() {
      hydrateAllMultiselectLookups()
    }

    public static func hydrateIfPresent() {
      if let existing = instance {
        existing.hydrateAllMultiselectLookups()
      } else if document.querySelector(".multiselect-lookup-view") != nil {
        instance = MultiselectLookupHydration()
      }
    }

    private func hydrateAllMultiselectLookups() {
      instances.removeAll { $0.pruneIfDisconnected() }
      let allLookups = document.querySelectorAll(".multiselect-lookup-view")

      for lookup in allLookups {
        guard !stringEquals(lookup.getAttribute("data-multiselect-hydrated") ?? "", "true") else { continue }
        lookup.setAttribute("data-multiselect-hydrated", "true")
        let instance = MultiselectLookupInstance(lookup: lookup)
        instances.append(instance)
      }
    }
  }
#endif
