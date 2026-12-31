import EmbeddedSwiftUtilities

enum LookupNavigation {
  case next, previous, first, last

  init?(key: String) {
    if stringEquals(key, "ArrowDown") { self = .next }
    else if stringEquals(key, "ArrowUp") { self = .previous }
    else if stringEquals(key, "Home") { self = .first }
    else if stringEquals(key, "End") { self = .last }
    else { return nil }
  }

  /// Search at most one circuit, including when all options are disabled.
  func destination(from index: Int?, count: Int, isDisabled: (Int) -> Bool) -> Int? {
    guard count > 0 else { return nil }
    var candidate: Int
    let step: Int
    switch self {
    case .next: (candidate, step) = ((index ?? -1) + 1, 1)
    case .previous: (candidate, step) = ((index ?? count) - 1, -1)
    case .first: (candidate, step) = (0, 1)
    case .last: (candidate, step) = (count - 1, -1)
    }
    for _ in 0..<count {
      if candidate < 0 { candidate = count - 1 }
      if candidate >= count { candidate = 0 }
      if !isDisabled(candidate) { return candidate }
      candidate += step
    }
    return nil
  }
}

#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import Foundation
  import HTMLBuilder
  import WebTypes

  /// A predictive text input that presents a dropdown menu with suggestions based on the current input value.
  public struct LookupView: HTMLContent {
    let id: String
    let name: String
    let menuItems: [MenuItemView.MenuItemData]
    let selectedValue: String
    let inputValue: String
    let placeholder: String
    let startIcon: String?
    let disabled: Bool
    let readonly: Bool
    let status: ValidationStatus
    let visibleItemLimit: Int?
    let showNoResults: Bool
    let `class`: String

    public enum ValidationStatus: String, Sendable {
      case `default`
      case error
    }

    public init(
      id: String,
      name: String,
      menuItems: [MenuItemView.MenuItemData] = [],
      selectedValue: String = "",
      inputValue: String = "",
      placeholder: String = "",
      startIcon: String? = nil,
      disabled: Bool = false,
      readonly: Bool = false,
      status: ValidationStatus = .default,
      visibleItemLimit: Int? = nil,
      showNoResults: Bool = true,
      class: String = ""
    ) {
      self.id = id
      self.name = name
      self.menuItems = menuItems
      self.selectedValue = selectedValue
      self.inputValue = inputValue
      self.placeholder = placeholder
      self.startIcon = startIcon
      self.disabled = disabled
      self.readonly = readonly
      self.status = status
      self.visibleItemLimit = visibleItemLimit
      self.showNoResults = showNoResults
      self.`class` = `class`
    }

    public func build() -> DOM.Node {
      return div {
        TextInputView(
          id: id,
          name: name,
          placeholder: placeholder,
          value: inputValue,
          type: .text,
          status: status == .error ? .error : .default,
          disabled: disabled,
          readonly: readonly,
          startIcon: startIcon
        )

        MenuView(
          menuItems: menuItems,
          selected: [selectedValue],
          expanded: false,
          visibleItemLimit: visibleItemLimit,
          showNoResultsSlot: showNoResults,
          class: "lookup-menu"
        ) {
          // No results message
          "No results found"
        }
      }
      .class(`class`.isEmpty ? "lookup-view" : "lookup-view \(`class`)")
      .style {
        selector("&") {
          position(.relative)
          display(.inlineBlock)
          minWidth(px(256))
        }
        descendant(".lookup-menu[data-expanded='true']") {
          display(.block)
        }
      }
    }
  }
#endif

#if CLIENT
  import DesignTokens
  import DOMBuilder
  import HTMLBuilder
  import WebAPIs
  import WebTypes

  private class LookupInstance: @unchecked Sendable {
    private var lookup: DOM.Element
    private var input: DOM.Element?
    private var menu: DOM.Element?
    private var menuItems: [DOM.Element] = []
    private var isOpen: Bool = false
    private var currentFocusIndex: Int = -1
    private var blurTimer: Int32 = 0
    private var suppressFocusOpen: Bool = false
    private var suppressFocusToken: Int = 0

    var isConnected: Bool { lookup.isConnected }

    private nonisolated(unsafe) static var openLookups: [LookupInstance] = []
    private nonisolated(unsafe) static var listeningOutside = false

    private static func listenOutside() {
      guard !listeningOutside else { return }
      listeningOutside = true
      _ = document.addEventListener(.mousedown) { event in
        guard let target = event.target else { return }
        openLookups.removeAll { !$0.lookup.isConnected }
        for instance in openLookups where instance.isOpen && !instance.lookup.contains(target) {
          instance.closeMenu()
        }
      }
    }

    init(lookup: DOM.Element) {
      self.lookup = lookup

      input = lookup.querySelector(".text-input-view input")
      menu = lookup.querySelector(".lookup-menu")

      if let menu = menu {
        menuItems = Array(menu.querySelectorAll(".menu-item-view"))
      }

      bindEvents()
    }

    private func bindEvents() {
      guard let input else { return }

      // Input focus - open menu unless focus is returning from Escape dismissal
      _ = input.addEventListener(.focus) { [self] _ in
        if self.suppressFocusOpen {
          self.suppressFocusOpen = false
          return
        }
        self.openMenu()
      }

      // Keep focus on the input while pressing a menu option so slow clicks
      // never lose the menu before click fires; close on real focusout leaving
      // the lookup or outside mousedown.
      if let menu {
        _ = menu.addEventListener(.mousedown) { event in
          event.preventDefault()
        }
      }
      _ = lookup.addEventListener("focusout") { [self] (event: Event) in
        guard self.isOpen else { return }
        if let next = event.payload.relatedTarget {
          if !self.lookup.contains(next) { self.closeMenu() }
          return
        }
        if self.blurTimer != 0 {
          clearTimeout(self.blurTimer)
          self.blurTimer = 0
        }
        self.blurTimer = setTimeout(0) { [self] in
          self.blurTimer = 0
          if let active = document.activeElement, self.lookup.contains(active) { return }
          self.closeMenu()
        }
      }
      _ = input.addEventListener(.blur) { [self] _ in
        if self.blurTimer != 0 {
          clearTimeout(self.blurTimer)
          self.blurTimer = 0
        }
        self.blurTimer = setTimeout(0) { [self] in
          self.blurTimer = 0
          if let active = document.activeElement, self.lookup.contains(active) { return }
          self.closeMenu()
        }
      }
      Self.listenOutside()

      // Input typing
      _ = input.addEventListener(.input) { [self] (event: Event) in
        self.openMenu()
        // Dispatch input event for filtering
        let event = CustomEvent(
          type: "lookup-input", detail: (input as? HTML.HTMLInputElement)?.value ?? "")
        self.lookup.dispatchEvent(event)
      }

      // Keyboard navigation
      _ = input.addEventListener(.keydown) { [self] (event: Event) in
        self.handleInputKeydown(event)
      }

      // Menu item clicks
      for (index, item) in menuItems.enumerated() {
        // List items need a programmatic focus target outside the Tab order.
        item.setAttribute("tabindex", "-1")
        _ = item.addEventListener(.click) { [self] _ in
          self.selectMenuItem(item)
        }

        _ = item.addEventListener(.keydown) { [self] (event: Event) in
          self.handleMenuItemKeydown(event, index: index)
        }

        _ = item.addEventListener(.focus) { [self] _ in
          self.currentFocusIndex = index
        }
      }
    }

    private func openMenu() {
      if blurTimer != 0 {
        clearTimeout(blurTimer)
        blurTimer = 0
      }
      menu?.setAttribute(data("expanded"), true)
      isOpen = true
      if !Self.openLookups.contains(where: { $0.lookup.id == self.lookup.id }) {
        Self.openLookups.append(self)
      }
    }

    private func closeMenu() {
      if blurTimer != 0 {
        clearTimeout(blurTimer)
        blurTimer = 0
      }
      menu?.setAttribute(data("expanded"), false)
      isOpen = false
      currentFocusIndex = -1
      Self.openLookups.removeAll { $0.lookup.id == self.lookup.id }
    }

    private func isItemDisabled(_ item: DOM.Element) -> Bool {
      stringEquals(item.getAttribute("aria-disabled") ?? "", "true")
    }

    private func selectMenuItem(_ item: DOM.Element) {
      guard !isItemDisabled(item) else { return }
      guard let value = item.getAttribute("data-value") else { return }

      // Update input value
      if let input = input {
        (input as? HTML.HTMLInputElement)?.value = value
      }

      // Emit selection event
      let event = CustomEvent(type: "lookup-select", detail: value)
      lookup.dispatchEvent(event)

      closeMenu()
    }

    private func handleInputKeydown(_ event: Event) {
      let key = event.key

      if stringEquals(key, "ArrowDown") || stringEquals(key, "ArrowUp") {
        event.preventDefault()
        if !isOpen { openMenu() }
        moveFocus(stringEquals(key, "ArrowDown") ? .first : .last, from: nil)
      } else if stringEquals(key, "Escape") {
        if isOpen {
          event.preventDefault()
          event.stopPropagation()
          closeMenu()
        }
      } else if stringEquals(key, "Enter") {
        if isOpen && currentFocusIndex >= 0 && currentFocusIndex < menuItems.count {
          event.preventDefault()
          selectMenuItem(menuItems[currentFocusIndex])
        }
      }
    }

    private func handleMenuItemKeydown(_ event: Event, index: Int) {
      let key = event.key

      if let movement = LookupNavigation(key: key) {
        event.preventDefault()
        moveFocus(movement, from: index)
      } else if stringEquals(key, "Escape") {
        event.preventDefault()
        event.stopPropagation()
        closeMenu()
        suppressFocusOpen = true
        suppressFocusToken += 1
        let token = suppressFocusToken
        input?.focus()
        _ = setTimeout(0) { [self] in
          if self.suppressFocusToken == token {
            self.suppressFocusOpen = false
          }
        }
      } else if stringEquals(key, "Enter") {
        event.preventDefault()
        selectMenuItem(menuItems[index])
      }
    }

    private func moveFocus(_ movement: LookupNavigation, from index: Int?) {
      if let next = movement.destination(
        from: index, count: menuItems.count, isDisabled: { isItemDisabled(menuItems[$0]) })
      {
        menuItems[next].focus()
      }
    }
  }

  public class LookupHydration: @unchecked Sendable {
    public static nonisolated(unsafe) var instance: LookupHydration?
    private var instances: [LookupInstance] = []

    public init() {
      hydrateAllLookups()
    }

    public static func hydrateIfPresent() {
      guard document.querySelector(".lookup-view") != nil else { return }
      if let instance {
        instance.hydrateAllLookups()
      } else {
        instance = LookupHydration()
      }
    }

    private func hydrateAllLookups() {
      instances.removeAll { !$0.isConnected }
      let allLookups = document.querySelectorAll(".lookup-view")

      for lookup in allLookups {
        guard !lookup.hasAttribute("data-lookup-hydrated") else { continue }
        lookup.setAttribute(data("lookup-hydrated"), "true")
        let instance = LookupInstance(lookup: lookup)
        instances.append(instance)
      }
    }
  }
#endif
