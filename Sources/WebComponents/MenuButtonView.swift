#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import Foundation
  import DOMBuilder
  import HTMLBuilder
  import WebTypes

  /// A button that displays a menu with actions when opened.
  public struct MenuButtonView: HTMLContent {
    public struct MenuItem {
      public let value: String
      public let label: String
      public let icon: DOM.Node?
      public let url: String?
      public let disabled: Bool
      public let destructive: Bool

      public init(
        value: String,
        label: String,
        url: String? = nil,
        icon: DOM.Node? = nil,
        disabled: Bool = false,
        destructive: Bool = false
      ) {
        self.value = value
        self.label = label
        self.url = url
        self.icon = icon
        self.disabled = disabled
        self.destructive = destructive
      }
    }

    let buttonLabel: String
    let buttonIcon: DOM.Node?
    let iconOnly: Bool
    let menuItems: [MenuItem]
    let buttonWeight: ButtonView.ButtonWeight
    let buttonColor: ButtonView.ButtonColor
    /// A chevron after the label, pointing down while the menu is closed
    /// and up while it is open: for a button whose label does not say it
    /// opens a menu.
    let chevron: Bool
    let disabled: Bool
    let ariaLabel: String?
    let size: ButtonView.ButtonSize
    let `class`: String
    let labelFontWeight: CSS.FontWeight
    let indicateSelection: Bool

    public init(
      buttonLabel: String,
      buttonIcon: DOM.Node? = nil,
      iconOnly: Bool = false,
      menuItems: [MenuItem],
      buttonWeight: ButtonView.ButtonWeight = .subtle,
      buttonColor: ButtonView.ButtonColor = .gray,
      chevron: Bool = false,
      disabled: Bool = false,
      ariaLabel: String? = nil,
      size: ButtonView.ButtonSize = .medium,
      class: String = "",
      labelFontWeight: CSS.FontWeight = fontWeightSemiBold,
      indicateSelection: Bool = false
    ) {
      self.buttonLabel = buttonLabel
      self.buttonIcon = buttonIcon
      self.iconOnly = iconOnly
      self.menuItems = menuItems
      self.buttonWeight = buttonWeight
      self.buttonColor = buttonColor
      self.chevron = chevron
      self.disabled = disabled
      self.ariaLabel = ariaLabel
      self.size = size
      self.`class` = `class`
      self.labelFontWeight = labelFontWeight
      self.indicateSelection = indicateSelection
    }

    public func build() -> DOM.Node {
      let token = String(UUID().uuidString.prefix(8))
      let menuID = "menu-button-menu-\(token)"
      let isIconOnly = iconOnly || (buttonIcon != nil && buttonLabel.isEmpty)

      return div {
        // Menu trigger button
        ButtonView(
          label: "",
          buttonColor: buttonColor,
          weight: buttonWeight,
          size: size,
          disabled: disabled,
          iconOnly: isIconOnly,
          ariaLabel: ariaLabel ?? (isIconOnly ? buttonLabel : nil),
          class: "menu-button-trigger",
          labelFontWeight: labelFontWeight
        ) {
          if let buttonIcon {
            span { buttonIcon }
              .class("button-icon")
              .ariaHidden(true)
          }
          if !buttonLabel.isEmpty && !isIconOnly {
            span { buttonLabel }
              .class("button-label")
          }
          if chevron {
            span {
              AnimatedUpDownChevronView(
                id: "menu-button-\(token)", size: size.labelIconSize
              )
            }
            .class("menu-button-trailing-icon")
            .ariaHidden(true)
          }
        }
        .ariaHaspopup("menu")
        .ariaExpanded(false)
        .ariaControls(menuID)

        // Menu
        div {
          for item in menuItems {
            if !item.disabled, let url = item.url, LinkView.isSafeURL(url) {
              a {
                renderItemContent(item)
              }
              .href(url)
              .class(item.destructive ? "menu-item menu-item-destructive" : "menu-item")
              .data("value", item.value)
              .data("menu-item", true)
              .data("destructive", item.destructive)
              .data("disabled", item.disabled)
              .role(.menuitem)
              .tabindex(item.disabled ? -1 : 0)
              .ariaDisabled(item.disabled)
            } else {
              div {
                renderItemContent(item)
              }
              .class(item.destructive ? "menu-item menu-item-destructive" : "menu-item")
              .data("value", item.value)
              .data("menu-item", true)
              .data("destructive", item.destructive)
              .data("disabled", item.disabled)
              .role(.menuitem)
              .tabindex(item.disabled ? -1 : 0)
              .ariaDisabled(item.disabled)
            }
          }
        }
        .id(menuID)
        .class("menu-button-menu")
        .data("menu-button-menu", true)
        .data("open", false)
        .role(.menu)
        .style {
          selector("&") {
            position(.absolute)
            top(perc(100))
            insetInlineStart(0)
            marginBlockStart(spacing4)
            minWidth(px(160))
            maxWidth(px(320))
            backgroundColor(backgroundColorBase)
            border(borderWidthBase, .solid, borderColorSubtle)
            borderRadius(borderRadiusBase)
            zIndex(zIndexDropdown)
            display(.none)
            maxHeight(px(400))
            overflowY(.auto)
            boxSizing(.borderBox)
          }
          selector("&[data-open='true']") {
            display(.block)
          }
          descendant(".menu-item") {
            display(.flex)
            alignItems(.center)
            gap(spacing12)
            // A row: 8 on every side of 16px type's 22px line, 38.
            padding(spacing8)
            fontSize(fontSizeMedium16)
            lineHeight(lineHeightSmall22)
            cursor(.pointer)
            userSelect(.none)
            boxSizing(.borderBox)
            color(colorBase)
            transition(transitionPropertyBase, transitionDurationBase, transitionTimingFunctionSystem)
            textDecoration(.none)
          }
          descendant(".menu-item[data-destructive='true']") {
            color(colorRed)
          }
          descendant(".menu-item[data-disabled='true']") {
            color(colorDisabled).important()
            cursor(.default).important()
            pointerEvents(.none).important()
          }
          descendant(".menu-item:hover:not([data-disabled='true'])") {
            backgroundColor(backgroundColorInteractiveSubtle).important()
            color(colorBlue).important()
          }
          descendant(".menu-item[data-destructive='true']:hover:not([data-disabled='true'])") {
            backgroundColor(backgroundColorRedSubtle).important()
            color(colorRed).important()
          }
          descendant(".menu-item:focus") {
            backgroundColor(backgroundColorInteractiveSubtle).important()
            outline(borderWidthThick, .solid, colorBlue).important()
          }
          descendant(".menu-item[data-destructive='true']:focus") {
            backgroundColor(backgroundColorRedSubtle).important()
            outline(borderWidthThick, .solid, colorRed).important()
          }
        }
      }
      .class(`class`.isEmpty ? "menu-button-view" : "menu-button-view \(`class`)")
      .data("menu-button", true)
      .style {
        selector("&") {
          position(.relative)
          display(.inlineBlock)
        }
        descendant(".menu-button-trigger .button-icon") {
          display(.flex)
          alignItems(.center)
          justifyContent(.center)
          height(lineHeightSmall22)
        }
        descendant(".menu-button-trailing-icon") {
          display(.flex)
          alignItems(.center)
          justifyContent(.center)
        }
      }
    }

    @HTMLBuilder
    func renderItemContent(_ item: MenuItem) -> [DOM.Node] {
      if let icon = item.icon {
        span { icon }
          .class("menu-item-icon")
          .ariaHidden(true)
          .style {
            selector("&") {
              display(.flex)
              alignItems(.center)
              justifyContent(.center)
              // Beside the item's text: its 22px line.
              width(lineHeightSmall22)
              height(lineHeightSmall22)
              // An icon a caller sized with the icon token fills it.
              customProperty("--size-icon-small", lineHeightSmall22.value)
              flexShrink(0)
            }
          }
      }
      span { item.label }
        .class("menu-item-text")
        .style {
          selector("&") {
            flex(1)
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

  public class MenuButtonHydration: @unchecked Sendable {
    public static nonisolated(unsafe) var instance: MenuButtonHydration?
    private var instances: [MenuButtonInstance] = []

    public init() {
      hydrateAllMenuButtons()
    }

    public static func hydrateIfPresent() {
      guard document.querySelector(".menu-button-view") != nil else { return }
      if let existing = instance {
        existing.hydrateAllMenuButtons()
      } else {
        instance = MenuButtonHydration()
      }
    }

    private func hydrateAllMenuButtons() {
      instances.removeAll { !$0.isConnected }
      let allMenuButtons = document.querySelectorAll("[data-menu-button=\"true\"]")

      for menuButton in allMenuButtons {
        if stringEquals(menuButton.getAttribute(data("menu-button-hydrated")) ?? "", "true") { continue }
        menuButton.setAttribute(data("menu-button-hydrated"), "true")
        let instance = MenuButtonInstance(menuButton: menuButton)
        instances.append(instance)
      }
    }
  }

  private class MenuButtonInstance: @unchecked Sendable {
    private var menuButton: DOM.Element
    private var trigger: DOM.Element?
    private var menu: DOM.Element?
    private var menuItems: [DOM.Element] = []
    private var chevron: AnimatedUpDownChevronInstance?
    private var isOpen: Bool = false
    private var currentFocusIndex: Int = -1
    private var focusOutTimer: Int32 = 0
    private var pointerDownInside: Bool = false

    var isConnected: Bool { menuButton.isConnected }

    init(menuButton: DOM.Element) {
      self.menuButton = menuButton

      let triggerEl = menuButton.querySelector(".menu-button-trigger")
      if let triggerEl, stringEquals(triggerEl.tagName, "BUTTON") {
        trigger = triggerEl
      } else {
        trigger = triggerEl?.querySelector("button") ?? triggerEl
      }
      menu = menuButton.querySelector("[data-menu-button-menu=\"true\"]")

      if let menu = menu {
        menuItems = Array(menu.querySelectorAll("[data-menu-item=\"true\"]"))
      }
      if let element = trigger?.querySelector(".animated-up-down-chevron-view") {
        chevron = AnimatedUpDownChevronInstance(element: element)
      }

      bindEvents()
    }

    private func bindEvents() {
      guard let trigger else { return }

      // Toggle button click
      _ = trigger.addEventListener(.click) { [self] _ in
        self.toggleMenu()
      }

      // Menu item clicks
      for (index, item) in menuItems.enumerated() {
        _ = item.addEventListener(.click) { [self] (event: Event) in
          self.selectMenuItem(item, event: event)
        }

        _ = item.addEventListener(.keydown) { [self] (event: Event) in
          self.handleMenuItemKeydown(event, index: index)
        }

        _ = item.addEventListener(.focus) { [self] _ in
          self.currentFocusIndex = index
        }
      }

      // Track pointer presses inside the component so Safari focusout with null
      // relatedTarget does not prematurely close before click runs.
      _ = menuButton.addEventListener(.mousedown) { [self] _ in
        guard self.isOpen else { return }
        self.pointerDownInside = true
      }

      // Close menu when focus leaves the entire component (e.g. Tab away).
      _ = menuButton.addEventListener("focusout") { [self] (event: Event) in
        guard self.isOpen else { return }
        if let next = event.payload.relatedTarget {
          if !self.menuButton.contains(next) {
            self.closeMenu(returnFocus: false)
          }
          return
        }
        if self.pointerDownInside { return }
        if self.focusOutTimer != 0 {
          clearTimeout(self.focusOutTimer)
          self.focusOutTimer = 0
        }
        self.focusOutTimer = setTimeout(0) { [self] in
          self.focusOutTimer = 0
          guard self.isOpen, !self.pointerDownInside else { return }
          if let active = document.activeElement, self.menuButton.contains(active) { return }
          self.closeMenu(returnFocus: false)
        }
      }

      // Click outside to close
      Self.listen()

      // Keyboard navigation on trigger
      _ = trigger.addEventListener(.keydown) { [self] (event: Event) in
        self.handleTriggerKeydown(event)
      }
    }

    private nonisolated(unsafe) static var opened: [MenuButtonInstance] = []
    private nonisolated(unsafe) static var listening = false
    private nonisolated(unsafe) static var made = 0
    private lazy var number: Int = {
      Self.made += 1
      return Self.made
    }()

    private static func listen() {
      guard !listening else { return }
      listening = true
      _ = document.addEventListener(.mouseup) { _ in
        opened.removeAll { !$0.menuButton.isConnected }
        for menu in opened {
          menu.pointerDownInside = false
        }
      }
      _ = document.addEventListener(.click) { (event: Event) in
        opened.removeAll { !$0.menuButton.isConnected }
        for menu in opened {
          menu.handleClickOutside(event)
        }
      }
    }

    private func toggleMenu() {
      if isOpen {
        closeMenu(returnFocus: true)
      } else {
        openMenu()
      }
    }

    private func openMenu(focusLast: Bool = false) {
      guard trigger?.hasAttribute("disabled") != true else { return }
      pointerDownInside = false
      if focusOutTimer != 0 {
        clearTimeout(focusOutTimer)
        focusOutTimer = 0
      }
      menu?.dataset["open"] = "true"
      trigger?.setAttribute(.ariaExpanded, "true")
      chevron?.setState(expanded: true)
      isOpen = true
      if !Self.opened.contains(where: { $0.number == number }) { Self.opened.append(self) }

      // Focus first or last enabled menu item
      if focusLast {
        focusLastItem()
      } else {
        focusFirstItem()
      }
    }

    private func isItemDisabled(_ item: DOM.Element) -> Bool {
      stringEquals(item.getAttribute("aria-disabled") ?? "", "true")
    }

    private func closeMenu(returnFocus: Bool = true) {
      if focusOutTimer != 0 {
        clearTimeout(focusOutTimer)
        focusOutTimer = 0
      }
      pointerDownInside = false
      menu?.dataset["open"] = "false"
      trigger?.setAttribute(.ariaExpanded, "false")
      chevron?.setState(expanded: false)
      isOpen = false
      Self.opened.removeAll { $0.number == number }
      currentFocusIndex = -1
      if returnFocus {
        trigger?.focus()
      }
    }

    private func selectMenuItem(_ item: DOM.Element, event: Event? = nil) {
      guard !isItemDisabled(item) else {
        event?.preventDefault()
        return
      }

      if stringEquals(item.tagName, "A"), let event,
        event.metaKey || event.ctrlKey || event.shiftKey || event.altKey || event.button != 0
      {
        closeMenu(returnFocus: false)
        return
      }

      if let value = item.getAttribute("data-value") {
        let selectEvent = CustomEvent(type: "menu-button-select", detail: value)
        menuButton.dispatchEvent(selectEvent)
      }

      if stringEquals(item.tagName, "A"), let href = item.getAttribute("href"),
        !stringIsEmpty(href), LinkView.isSafeURL(href)
      {
        event?.preventDefault()
        closeMenu(returnFocus: false)
        window.location.href = href
        return
      }

      closeMenu(returnFocus: true)
    }

    private func handleTriggerKeydown(_ event: Event) {
      let key = event.key

      if stringEquals(key, "ArrowDown") {
        event.preventDefault()
        if !isOpen {
          openMenu(focusLast: false)
        } else {
          focusFirstItem()
        }
      } else if stringEquals(key, "ArrowUp") {
        event.preventDefault()
        if !isOpen {
          openMenu(focusLast: true)
        } else {
          focusLastItem()
        }
      } else if stringEquals(key, "Escape") {
        if isOpen {
          event.preventDefault()
          event.stopPropagation()
          closeMenu(returnFocus: true)
        }
      }
    }

    private func handleMenuItemKeydown(_ event: Event, index: Int) {
      let key = event.key

      if stringEquals(key, "ArrowDown") {
        event.preventDefault()
        focusNextItem()
      } else if stringEquals(key, "ArrowUp") {
        event.preventDefault()
        focusPreviousItem()
      } else if stringEquals(key, "Home") {
        event.preventDefault()
        focusFirstItem()
      } else if stringEquals(key, "End") {
        event.preventDefault()
        focusLastItem()
      } else if stringEquals(key, "Escape") {
        event.preventDefault()
        event.stopPropagation()
        closeMenu(returnFocus: true)
      } else if stringEquals(key, "Enter") || stringEquals(key, " ") {
        event.preventDefault()
        selectMenuItem(menuItems[index])
      }
    }

    private func focusNextItem() {
      let count = menuItems.count
      guard count > 0 else { return }
      let start = currentFocusIndex < 0 ? 0 : (currentFocusIndex + 1) % count
      for step in 0..<count {
        let idx = (start + step) % count
        if !isItemDisabled(menuItems[idx]) {
          currentFocusIndex = idx
          menuItems[idx].focus()
          return
        }
      }
    }

    private func focusPreviousItem() {
      let count = menuItems.count
      guard count > 0 else { return }
      let start = currentFocusIndex <= 0 ? (count - 1) : (currentFocusIndex - 1)
      for step in 0..<count {
        let idx = (start - step + count) % count
        if !isItemDisabled(menuItems[idx]) {
          currentFocusIndex = idx
          menuItems[idx].focus()
          return
        }
      }
    }

    private func focusFirstItem() {
      for (idx, item) in menuItems.enumerated() where !isItemDisabled(item) {
        currentFocusIndex = idx
        item.focus()
        return
      }
    }

    private func focusLastItem() {
      for idx in stride(from: menuItems.count - 1, through: 0, by: -1) where !isItemDisabled(menuItems[idx]) {
        currentFocusIndex = idx
        menuItems[idx].focus()
        return
      }
    }

    private func handleClickOutside(_ event: Event) {
      guard isOpen, let target = event.target else { return }

      if !menuButton.contains(target) {
        closeMenu(returnFocus: false)
      }
    }
  }
#endif
