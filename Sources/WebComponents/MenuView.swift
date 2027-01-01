#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import Foundation
  import HTMLBuilder
  import WebTypes

  /// A Menu displays a list of available options, suggestions, or actions.
  public struct MenuView: HTMLContent {
    let menuItems: [MenuItemView.MenuItemData]
    let menuGroups: [MenuGroupData]
    let footer: MenuItemView.MenuItemData?
    let selected: [String]
    let expanded: Bool
    let showPending: Bool
    let visibleItemLimit: Int?
    let showThumbnail: Bool
    let semiboldLabel: Bool
    let hideDescriptionOverflow: Bool
    let searchQuery: String
    let multiselect: Bool
    let pendingContent: [DOM.Node]
    let noResultsContent: [DOM.Node]
    let showNoResultsSlot: Bool?
    let `class`: String
    let listID: String?
    let ariaLabelledby: String?

    /// Data structure for menu groups (groups multiple MenuItems)
    public struct MenuGroupData: Sendable {
      let title: String
      let hideTitle: Bool
      let description: String?
      let icon: String?
      let items: [MenuItemView.MenuItemData]

      public init(
        title: String,
        hideTitle: Bool = false,
        description: String? = nil,
        icon: String? = nil,
        items: [MenuItemView.MenuItemData]
      ) {
        self.title = title
        self.hideTitle = hideTitle
        self.description = description
        self.icon = icon
        self.items = items
      }
    }

    public init(
      menuItems: [MenuItemView.MenuItemData] = [],
      menuGroups: [MenuGroupData] = [],
      footer: MenuItemView.MenuItemData? = nil,
      selected: [String] = [],
      expanded: Bool = false,
      showPending: Bool = false,
      visibleItemLimit: Int? = nil,
      showThumbnail: Bool = false,
      semiboldLabel: Bool = false,
      hideDescriptionOverflow: Bool = false,
      searchQuery: String = "",
      multiselect: Bool = false,
      showNoResultsSlot: Bool? = nil,
      class: String = "",
      listID: String? = nil,
      ariaLabelledby: String? = nil,
      @HTMLBuilder pending: () -> [DOM.Node] = { [] },
      @HTMLBuilder noResults: () -> [DOM.Node] = { [] }
    ) {
      self.menuItems = menuItems
      self.menuGroups = menuGroups
      self.footer = footer
      self.selected = selected
      self.expanded = expanded
      self.showPending = showPending
      self.visibleItemLimit = visibleItemLimit
      self.showThumbnail = showThumbnail
      self.semiboldLabel = semiboldLabel
      self.hideDescriptionOverflow = hideDescriptionOverflow
      self.searchQuery = searchQuery
      self.multiselect = multiselect
      self.showNoResultsSlot = showNoResultsSlot
      self.`class` = `class`
      self.listID = listID
      self.ariaLabelledby = ariaLabelledby
      self.pendingContent = pending()
      self.noResultsContent = noResults()
    }

    public func build() -> DOM.Node {
      let hasVisibleLimit = visibleItemLimit != nil && visibleItemLimit! > 0
      let allItems = menuItems + menuGroups.flatMap { $0.items }
      let hasItems = !allItems.isEmpty
      let shouldShowNoResults = showNoResultsSlot ?? !hasItems
      let hasGroups = !menuGroups.isEmpty
      let hasPendingContent = !pendingContent.isEmpty
      let limitClass = hasVisibleLimit ? " menu-has-visible-limit" : ""
      let menuClass = `class`.isEmpty ? "menu-view\(limitClass)" : "menu-view\(limitClass) \(`class`)"

      let idPrefix = (listID.flatMap { $0.isEmpty ? nil : $0 }) ?? "menu-\(UUID().uuidString.prefix(8))"
      // Render individual menu item using MenuItemView
      func renderMenuItem(_ item: MenuItemView.MenuItemData, itemIndex: Int, isFooter: Bool = false)
        -> MenuItemView
      {
        let isSelected = selected.contains(item.value)
        let thumbnail =
          item.thumbnail != nil ? MenuItemView.Thumbnail(url: item.thumbnail!, alt: "") : nil

        return MenuItemView(
          id: "\(idPrefix)-item-\(itemIndex)",
          value: item.value,
          disabled: item.disabled,
          selected: isSelected,
          label: item.label ?? "",
          icon: item.icon,
          showThumbnail: showThumbnail,
          thumbnail: thumbnail,
          description: item.description,
          searchQuery: searchQuery,
          semiboldLabel: semiboldLabel,
          hideDescriptionOverflow: hideDescriptionOverflow,
          multiselect: multiselect,
          class: isFooter ? "menu-footer-item" : ""
        )
      }

      var groupStarts: [Int] = []
      var nextIndex = 0
      for group in menuGroups {
        groupStarts.append(nextIndex)
        nextIndex += group.items.count
      }
      let ungroupedStart = nextIndex

      var menuList = ul {
        // Pending state
        if showPending {
          li {
            ProgressBarView(inline: true)

            if hasPendingContent && !hasItems {
              div { pendingContent }
                .class("menu-pending-content")
            }
          }
          .class("menu-pending")
        }

        // No results message
        if shouldShowNoResults && !noResultsContent.isEmpty && !showPending {
          li {
            noResultsContent
          }
          .class("menu-no-results")
        }

        // Menu groups
        if hasGroups {
          for (index, group) in menuGroups.enumerated() {
            li {
              // Group divider (for visually-hidden titles)
              if group.hideTitle && index > 0 {
                hr()
                  .class("menu-group-divider")
                  .ariaHidden(true)
              }

              // Group header
              let groupTitleID = "\(idPrefix)-group-\(index)-title"
              div {
                h3 { group.title }
                  .id(groupTitleID)
                  .class("menu-group-title")
                  .data("hidden", group.hideTitle)

                if let desc = group.description {
                  p { desc }
                    .class("menu-group-description")
                }
              }
              .class("menu-group-header")
              .data("title-hidden", group.hideTitle)

              // Group items
              ul {
                for (offset, item) in group.items.enumerated() {
                  let currentIndex = groupStarts[index] + offset
                  renderMenuItem(item, itemIndex: currentIndex)
                }
              }
              .class("menu-group-list")
              .role(.group)
              .ariaLabelledby(groupTitleID)
            }
            .class("menu-group")
          }
        }

        // Individual menu items (not in groups)
        if !menuItems.isEmpty {
          for (offset, item) in menuItems.enumerated() {
            renderMenuItem(item, itemIndex: ungroupedStart + offset)
          }
        }

        // Footer item
        if let footerItem = footer {
          renderMenuItem(footerItem, itemIndex: allItems.count, isFooter: true)
        }
      }
      .class("menu-list")
      .role(.listbox)
      .ariaMultiselectable(multiselect)
      if let listID, !listID.isEmpty {
        menuList = menuList.id(listID)
      }
      if let ariaLabelledby, !ariaLabelledby.isEmpty {
        menuList = menuList.ariaLabelledby(ariaLabelledby)
      }

      var container = div {
        menuList
      }
      .class(menuClass)
      .setAttribute(data("expanded"), expanded)
      if hasVisibleLimit, let visibleItemLimit {
        container = container.addingAttribute("style", "--menu-visible-limit: \(visibleItemLimit)")
      }
      return container.style {
        selector("&") {
          position(.absolute)
          top(perc(100))
          insetInlineStart(0)
          insetInlineEnd(0)
          marginBlockStart(spacing4)
          backgroundColor(backgroundColorBase)
          border(borderWidthBase, .solid, borderColorSubtle)
          borderRadius(borderRadiusBase)
          zIndex(zIndexDropdown)
          minWidth(minWidthMedium)
          maxWidth(maxWidthBase)
          boxSizing(.borderBox)
        }
        selector("&.menu-has-visible-limit") { overflowY(.auto) }
        descendant(".menu-list") {
          listStyle(.none)
          margin(0)
          padding(0)
        }
        selector("&.menu-has-visible-limit .menu-list") {
          CSS.Property("max-height", "calc(var(--menu-visible-limit) * \(minSizeInteractivePointer.value))")
          overflowY(.auto)
        }
        selector("& .menu-group", "& .menu-group-list") {
          listStyle(.none)
          margin(0)
          padding(0)
        }
        selector("& .menu-group-header[data-title-hidden='false']") {
          display(.flex)
          alignItems(.center)
          gap(spacing8)
          // A row: 8 on every side, at least 40.
          padding(spacing8)
          minHeight(minSizeInteractiveTouch)
          boxSizing(.borderBox)
        }
        descendant(".menu-group-title") {
          fontFamily(typographyFontSans)
          fontSize(fontSizeMedium16)
          fontWeight(fontWeightSemiBold)
          lineHeight(lineHeightSmall22)
          color(colorSubtle)
          margin(0)
        }
        descendant(".menu-group-title[data-hidden='true']") {
          position(.absolute)
          width(px(1))
          height(px(1))
          margin(px(-1))
          padding(0)
          overflow(.hidden)
          clip(rect(0, 0, 0, 0))
          whiteSpace(.nowrap)
          borderWidth(0)
        }
        descendant(".menu-group-description") {
          fontFamily(typographyFontSans)
          fontSize(fontSizeMedium16)
          lineHeight(lineHeightSmall22)
          color(colorSubtle)
          margin(0)
        }
        descendant(".menu-group-divider") {
          height(borderWidthBase)
          backgroundColor(borderColorSubtle)
          margin(spacing8, spacing0)
          border(.none)
        }
        descendant(".menu-pending") { padding(spacing12) }
        descendant(".menu-pending-content") {
          marginBlockStart(spacing8)
          fontFamily(typographyFontSans)
          fontSize(fontSizeMedium16)
          lineHeight(lineHeightSmall22)
          color(colorSubtle)
        }
        descendant(".menu-no-results") {
          padding(spacing12)
          fontFamily(typographyFontSans)
          fontSize(fontSizeMedium16)
          lineHeight(lineHeightSmall22)
          color(colorSubtle)
          textAlign(.center)
        }
        selector("&[data-expanded='false']") { display(.none).important() }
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

  private class MenuInstance: @unchecked Sendable {
    let menu: DOM.Element
    private var menuItems: [DOM.Element] = []
    private var highlightedIndex: Int = -1
    private var highlightedItemID: Int32?
    private var multiselect: Bool = false

    init(menu: DOM.Element) {
      self.menu = menu
      syncItems()
      bindEvents()
    }

    func reconcile() {
      syncItems()
      bindListScrollIfNeeded()
    }

    private func syncItems() {
      if let list = menu.querySelector(".menu-list"), list.closest(".menu-view")?.id == menu.id {
        if let ariaMulti = list.getAttribute("aria-multiselectable") {
          multiselect = stringEquals(ariaMulti, "true")
        } else {
          multiselect = false
        }
      }

      menuItems = menu.querySelectorAll(".menu-item-view:not(.menu-footer-item)").filter {
        $0.closest(".menu-view")?.id == menu.id
      }

      if let previousID = highlightedItemID {
        if let remapped = menuItems.firstIndex(where: { $0.id == previousID && !isItemDisabled($0) }) {
          highlightedIndex = remapped
        } else {
          highlightedIndex = -1
          highlightedItemID = nil
        }
      } else if highlightedIndex >= menuItems.count {
        highlightedIndex = -1
      }
    }

    private func ownedItem(for event: Event) -> DOM.Element? {
      guard let item = event.target?.closest(".menu-item-view:not(.menu-footer-item)"),
        item.closest(".menu-view")?.id == menu.id
      else { return nil }
      return item
    }

    private func bindListScrollIfNeeded() {
      guard let list = menu.querySelector(".menu-list"),
        list.closest(".menu-view")?.id == menu.id,
        !list.hasAttribute("data-menu-list-bound")
      else { return }
      list.setAttribute(data("menu-list-bound"), "true")
      _ = list.addEventListener(.scroll) { [self] _ in
        let scrollTop = list.scrollTop
        let scrollHeight = list.scrollHeight
        let clientHeight = list.offsetHeight

        // Near bottom (within 50px)
        if scrollTop + clientHeight >= scrollHeight - 50 {
          let event = CustomEvent(type: "menu-load-more", detail: "")
          self.menu.dispatchEvent(event)
        }
      }
    }

    private func bindEvents() {
      // Delegated selection and highlight handlers on the menu root so options
      // replaced in place remain interactive without per-item rebinding.
      _ = menu.addEventListener("menu-item-change") { [self] (event: Event) in
        guard let item = self.ownedItem(for: event), !self.isItemDisabled(item) else { return }
        self.syncItems()
        let value = event.detail

        let isSelected = stringEquals(item.getAttribute("aria-selected") ?? "", "true")
        let newSelected = !isSelected

        if self.multiselect {
          item.setAttribute(.ariaSelected, newSelected)
          item.setAttribute(data("selected"), newSelected)
        } else {
          for otherItem in self.menuItems {
            otherItem.setAttribute(.ariaSelected, false)
            otherItem.setAttribute(data("selected"), false)
          }
          item.setAttribute(.ariaSelected, true)
          item.setAttribute(data("selected"), true)
          self.menu.setAttribute(data("expanded"), false)
        }

        let menuEvent = CustomEvent(type: "menu-item-select", detail: value)
        self.menu.dispatchEvent(menuEvent)
      }

      _ = menu.addEventListener("menu-item-highlight") { [self] (event: Event) in
        guard let item = self.ownedItem(for: event), !self.isItemDisabled(item) else { return }
        self.syncItems()
        if let index = self.menuItems.firstIndex(where: { $0.id == item.id }) {
          self.highlightedIndex = index
          self.highlightedItemID = item.id
          self.updateHighlight()
        }
      }

      bindListScrollIfNeeded()
    }

    private func isItemDisabled(_ item: DOM.Element) -> Bool {
      item.hasAttribute("disabled")
        || stringEquals(item.getAttribute("aria-disabled") ?? "", "true")
        || stringEquals(item.getAttribute(data("disabled")) ?? "", "true")
    }

    public func handleKeydown(_ key: String) -> Bool {
      syncItems()
      guard !menuItems.isEmpty else { return false }

      if stringEquals(key, "ArrowDown") {
        var next = highlightedIndex + 1
        while next < menuItems.count && isItemDisabled(menuItems[next]) { next += 1 }
        if next < menuItems.count {
          highlightedIndex = next
          highlightedItemID = menuItems[next].id
          updateHighlight()
          scrollToHighlighted()
        }
        return true
      } else if stringEquals(key, "ArrowUp") {
        var prev = highlightedIndex < 0 ? menuItems.count - 1 : highlightedIndex - 1
        while prev >= 0 && isItemDisabled(menuItems[prev]) { prev -= 1 }
        if prev >= 0 {
          highlightedIndex = prev
          highlightedItemID = menuItems[prev].id
          updateHighlight()
          scrollToHighlighted()
        }
        return true
      } else if stringEquals(key, "Home") {
        for i in 0..<menuItems.count where !isItemDisabled(menuItems[i]) {
          highlightedIndex = i
          highlightedItemID = menuItems[i].id
          updateHighlight()
          scrollToHighlighted()
          break
        }
        return true
      } else if stringEquals(key, "End") {
        var i = menuItems.count - 1
        while i >= 0 {
          if !isItemDisabled(menuItems[i]) {
            highlightedIndex = i
            highlightedItemID = menuItems[i].id
            updateHighlight()
            scrollToHighlighted()
            break
          }
          i -= 1
        }
        return true
      } else if stringEquals(key, "Enter") {
        if highlightedIndex >= 0 && highlightedIndex < menuItems.count {
          let item = menuItems[highlightedIndex]
          if !isItemDisabled(item) {
            item.click()
          }
        }
        return true
      } else if stringEquals(key, "Escape") {
        menu.setAttribute(data("expanded"), false)
        return true
      } else {
        return false
      }
    }

    private func updateHighlight() {
      for (index, item) in menuItems.enumerated() {
        if index == highlightedIndex {
          item.setAttribute(data("highlighted"), true)

          // Dispatch keyboard navigation event carrying the active option ID
          let event = CustomEvent(type: "menu-item-keyboard-nav", detail: item.getAttribute("id") ?? "")
          menu.dispatchEvent(event)
        } else {
          item.dataset["highlighted"] = "false"
        }
      }
    }

    private func scrollToHighlighted() {
      guard highlightedIndex >= 0 && highlightedIndex < menuItems.count else { return }
      let item = menuItems[highlightedIndex]

      // Scroll into view if needed
      item.scrollIntoView(
        .init(block: CSSOM.ScrollIntoViewOptions.nearest, inline: CSSOM.ScrollIntoViewOptions.nearest))
    }

    public func getHighlightedMenuItem() -> DOM.Element? {
      syncItems()
      guard highlightedIndex >= 0 && highlightedIndex < menuItems.count else { return nil }
      return menuItems[highlightedIndex]
    }
  }

  public class MenuHydration: @unchecked Sendable {
    public static nonisolated(unsafe) var instance: MenuHydration?
    private var instances: [MenuInstance] = []

    public init() {
      hydrateAllMenus()
    }

    public static func hydrateIfPresent() {
      pruneDisconnected()
      guard document.querySelector(".menu-view") != nil else { return }
      if let instance {
        instance.hydrateAllMenus()
      } else {
        instance = MenuHydration()
      }
    }

    static func pruneDisconnected() {
      instance?.instances.removeAll { !$0.menu.isConnected }
      fragments.removeAll { !$0.menu.isConnected }
    }

    private static func findInstance(for menu: DOM.Element) -> MenuInstance? {
      if let hydrated = instance {
        for item in hydrated.instances where item.menu.id == menu.id {
          return item
        }
      }
      for item in fragments where item.menu.id == menu.id {
        return item
      }
      return nil
    }

    /// The menus a fragment brought in after the page was hydrated, each
    /// bound once; surviving menus reconcile any replaced options.
    public static func hydrate(in root: DOM.Element) {
      pruneDisconnected()
      for menu in root.querySelectorAll(".menu-view") {
        if menu.hasAttribute("data-menu-hydrated") {
          if let existing = findInstance(for: menu) {
            existing.reconcile()
            continue
          }
        }
        menu.setAttribute(data("menu-hydrated"), "true")
        fragments.append(MenuInstance(menu: menu))
      }
    }
    private static nonisolated(unsafe) var fragments: [MenuInstance] = []

    public static func handleKeydown(in menu: DOM.Element, key: String) -> Bool {
      if let existing = findInstance(for: menu) {
        return existing.handleKeydown(key)
      }
      return false
    }

    private func hydrateAllMenus() {
      for menu in document.querySelectorAll(".menu-view") {
        if menu.hasAttribute("data-menu-hydrated") {
          if let existing = Self.findInstance(for: menu) {
            existing.reconcile()
            continue
          }
        }
        menu.setAttribute(data("menu-hydrated"), "true")
        instances.append(MenuInstance(menu: menu))
      }
    }
  }
#endif
