import EmbeddedSwiftUtilities

/// Pure WASM-safe inline-flow axis and keyboard/scroll geometry helpers for
/// `TabsView`, handling horizontal (`horizontal-tb` LTR/RTL) and vertical
/// (`vertical-rl`, `vertical-lr`, `sideways-rl`, `sideways-lr` LTR/RTL) modes.
internal struct TabsFlowAxis: Sendable, Equatable {
  let isVertical: Bool
  let isInlineReversed: Bool

  init(writingMode: String, direction: String) {
    let mode = stringLowercased(stringTrim(writingMode))
    let dir = stringLowercased(stringTrim(direction))
    let isRTL = stringEquals(dir, "rtl")
    let vertical = stringStartsWith(mode, "vertical-") || stringStartsWith(mode, "sideways-")
    self.isVertical = vertical
    if vertical {
      self.isInlineReversed = stringEquals(mode, "sideways-lr") ? !isRTL : isRTL
    } else {
      self.isInlineReversed = isRTL
    }
  }

  /// Navigation step (`-1` previous, `+1` next) along the inline axis for an
  /// arrow key, or `nil` for orthogonal keys.
  func keyDelta(for key: String) -> Int? {
    if isVertical {
      if stringEquals(key, "ArrowUp") || stringEquals(key, "Up") {
        return isInlineReversed ? 1 : -1
      }
      if stringEquals(key, "ArrowDown") || stringEquals(key, "Down") {
        return isInlineReversed ? -1 : 1
      }
      return nil
    } else {
      if stringEquals(key, "ArrowLeft") || stringEquals(key, "Left") {
        return isInlineReversed ? 1 : -1
      }
      if stringEquals(key, "ArrowRight") || stringEquals(key, "Right") {
        return isInlineReversed ? -1 : 1
      }
      return nil
    }
  }

  /// Physical `(x, y)` scroll delta for a logical step (`-1` prev, `+1` next).
  func scrollDelta(direction: Int, step: Double = 200.0) -> (x: Double, y: Double) {
    let amount = (isInlineReversed ? -step : step) * Double(direction)
    return isVertical ? (x: 0, y: amount) : (x: amount, y: 0)
  }

  /// Overflow and prev/next scroll-button states along the inline axis.
  func scrollState(
    scrollWidth: Double,
    clientWidth: Double,
    scrollLeft: Double,
    scrollHeight: Double,
    clientHeight: Double,
    scrollTop: Double
  ) -> (hasOverflow: Bool, canScrollPrev: Bool, canScrollNext: Bool) {
    let scrollExtent = isVertical ? scrollHeight : scrollWidth
    let clientExtent = isVertical ? clientHeight : clientWidth
    let rawOffset = isVertical ? scrollTop : scrollLeft
    let offset = rawOffset < 0 ? -rawOffset : rawOffset
    let hasOverflow = scrollExtent > clientExtent
    let canScrollPrev = offset > 0
    let canScrollNext = offset < (scrollExtent - clientExtent - 1)
    return (hasOverflow, canScrollPrev, canScrollNext)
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

  /// Tabs consist of two or more tab items for navigating between different sections of content.
  public struct TabsView: HTMLContent {
    let tabs: [TabView]
    let activeTab: String?
    let bordered: Bool
    let variant: Variant
    let `class`: String
    let fullWidth: Bool
    let localStorageKey: String?
    /// Which query parameter carries this tab set's selection.
    /// Two tab sets can share a page—Mission Control has one per room—and
    /// they cannot both be "tab".
    let queryParam: String
    /// What its tabs' and panels' ids start with, so two tab sets naming
    /// the same tab on one page (the records tabs and the header search
    /// menu's) do not share ids: `{idPrefix}tab-{name}`, `{idPrefix}panel-{name}`.
    let idPrefix: String
    /// Shared `aria-controls` target for panel-less tab buttons (e.g. search
    /// category tabs controlling one shared search region).
    let controlsID: String?

    /// Visual style variant for tab buttons
    public enum Variant: String, Sendable {
      /// Underline active tab, transparent background
      case quiet
      /// Pill-shaped tabs, filled background on active tab
      case solid
    }

    public init(
      tabs: [TabView],
      activeTab: String? = nil,
      bordered: Bool = false,
      variant: Variant = .quiet,
      class: String = "",
      fullWidth: Bool = false,
      localStorageKey: String? = nil,
      queryParam: String = "tab",
      idPrefix: String = "",
      controlsID: String? = nil
    ) {
      self.tabs = tabs
      if let activeTab, tabs.contains(where: { $0.name == activeTab && !$0.disabled }) {
        self.activeTab = activeTab
      } else {
        self.activeTab = tabs.first(where: { !$0.disabled })?.name
      }
      self.bordered = bordered
      self.variant = variant
      self.`class` = `class`
      self.fullWidth = fullWidth
      self.localStorageKey = localStorageKey
      self.queryParam = queryParam
      self.idPrefix = idPrefix
      self.controlsID = controlsID
    }

    public func build() -> DOM.Node {
      let active = activeTab ?? ""
      let isNavigationMode =
        !tabs.isEmpty
        && tabs.allSatisfy {
          if let url = $0.url { return LinkView.isSafeURL(url) }
          return false
        }

      return div {
        div {
          // Scroll buttons only for quiet variant (solid wraps instead)
          if variant == .quiet {
            button { ChevronLeftIconView(size: lineHeightSmall22) }
              .type(.button)
              .class("tabs-scroll-button tabs-scroll-prev")
              .ariaLabel("Scroll to previous tabs")
              .data("scroll", "prev")
              .data("visible", false)
          }

          if isNavigationMode {
            nav {
              // Solid tabs: the active tab's pill glides to the tab chosen.
              if variant == .solid { SlidingPillView() }
              for tab in tabs {
                let isActive = !tab.disabled && tab.name == active
                let tabClass = tab.`class`.isEmpty ? "tab-view" : "tab-view \(tab.`class`)"
                if let url = tab.url, LinkView.isSafeURL(url) {
                  var link = a { tab.label.isEmpty ? tab.name : tab.label }
                    .class(tabClass)
                    .id("\(idPrefix)tab-\(tab.name)")
                    .data("tab-name", tab.name)
                    .data("active", isActive ? "true" : "false")
                  if tab.disabled {
                    link = link.ariaDisabled(true).tabindex(-1)
                  } else {
                    link = link.href(url)
                    if isActive { link = link.ariaCurrent("page") }
                  }
                  link
                }
              }
            }
            .class("tabs-list")
            .ariaLabel("Tabs")
          } else {
            div {
              // Solid tabs: the active tab's pill glides to the tab chosen.
              if variant == .solid { SlidingPillView() }
              for tab in tabs {
                let isActive = !tab.disabled && tab.name == active
                let tabClass = tab.`class`.isEmpty ? "tab-view" : "tab-view \(tab.`class`)"

                if let url = tab.url, LinkView.isSafeURL(url) {
                  var link = a { tab.label.isEmpty ? tab.name : tab.label }
                    .class(tabClass)
                    .id("\(idPrefix)tab-\(tab.name)")
                    .data("tab-name", tab.name)
                    .data("active", isActive ? "true" : "false")
                  if tab.disabled {
                    link = link.ariaDisabled(true).tabindex(-1)
                  } else {
                    link = link.href(url)
                    if isActive { link = link.ariaCurrent("page") }
                  }
                  link
                } else {
                  var tabButton = button { tab.label.isEmpty ? tab.name : tab.label }
                    .type(.button)
                    .class(tabClass)
                    .role("tab")
                    .ariaSelected(isActive)
                    .id("\(idPrefix)tab-\(tab.name)")
                    .data("tab-name", tab.name)
                    .data("active", isActive ? "true" : "false")
                    .disabled(tab.disabled)
                    .tabindex(isActive ? 0 : -1)
                  if !tab.content.isEmpty {
                    tabButton = tabButton.ariaControls("\(idPrefix)panel-\(tab.name)")
                  } else if let controlsID, !controlsID.isEmpty {
                    tabButton = tabButton.ariaControls(controlsID)
                  }
                  tabButton
                }
              }
            }
            .class("tabs-list")
            .role("tablist")
          }

          if variant == .quiet {
            button { ChevronRightIconView(size: lineHeightSmall22) }
              .type(.button)
              .class("tabs-scroll-button tabs-scroll-next")
              .ariaLabel("Scroll to next tabs")
              .data("scroll", "next")
              .data("visible", false)
          }
        }
        .class("tabs-header")

        if !isNavigationMode {
          for tab in tabs where !tab.content.isEmpty {
            let isActive = !tab.disabled && tab.name == active
            section {
              tab.content
            }
            .class("tab-panel")
            .role("tabpanel")
            .id("\(idPrefix)panel-\(tab.name)")
            .data("tab-panel", tab.name)
            .ariaLabelledby("\(idPrefix)tab-\(tab.name)")
            .tabindex(0)
            .hidden(!isActive)
          }
        }
      }
      .class(
        [
          "tabs-view",
          bordered ? "tabs-bordered" : nil,
          fullWidth ? "tabs-full-width" : nil,
          "tabs-\(variant.rawValue)",
          `class`.isEmpty ? nil : `class`,
        ].compactMap { $0 }.joined(separator: " ")
      )
      .data("active-tab", active)
      .data("local-storage-key", localStorageKey ?? "")
      .data("query-param", queryParam)
      // ZERO REPETITION—every selector and property is declared exactly once
      // in this single style block. The descendant/child/selector chains below
      // cover every visual state for the root, header, list, both tab button
      // variants (<a> and <button>), scroll buttons, and panels.
      .style {
        // Self—root .tabs-view container
        selector("&") {
          display(.block)
          fontFamily(typographyFontSans)
        }
        selector("&.tabs-bordered") {
          border(borderWidthBase, .solid, borderColorSubtle)
          borderRadius(borderRadiusBase)
        }
        selector("&.tabs-full-width") {
          width(perc(100))
        }

        // Header strip wrapping the scroll buttons + tab list
        child(".tabs-header") {
          display(.flex)
          alignItems(.center)
          position(.relative)
          overflow(.hidden)
        }
        selector("&.tabs-quiet > .tabs-header") { gap(0) }
        selector("&.tabs-solid > .tabs-header") { gap(spacing4) }

        // Tab list (the .tabs-list row holding every tab button)
        child(".tabs-header .tabs-list") {
          display(.flex)
          margin(0)
          padding(0)
          listStyle(.none)
          flexGrow(1)
        }
        selector("&.tabs-quiet > .tabs-header .tabs-list") {
          gap(spacing4)
          overflow(.auto)
          scrollbarWidth(.none)
          pseudoElement(.webkitScrollbar) { display(.none).important() }
        }
        selector("&.tabs-solid > .tabs-header .tabs-list") {
          position(.relative)
          gap(spacing8)
          flexWrap(.wrap)
          // Its own stacking context: the tabs' fills (below) paint over the
          // list, under the pill.
          CSS.Property("isolation", "isolate")
        }

        // Tab items—ONE rule chain covers both navigation <a> links and <button role="tab"> controls
        selector("& .tab-view") {
          display(.flex)
          alignItems(.center)
          justifyContent(.center)
          whiteSpace(.nowrap)
          textAlign(.center)
          // A transparent 1px border on every side puts both variants on the
          // control heights: both 48, the large control height.
          border(borderWidthBase, .solid, borderColorTransparent)
          cursor(cursorBaseHover)
          transition(transitionPropertyBase, transitionDurationBase, transitionTimingFunctionSystem)
          // Reduced motion: the selection switches at once, its label with
          // the pill (user, 2026-10-08).
          media(prefersReducedMotion(.reduce)) { transition(.none).important() }
          position(.relative)
          fontFamily(typographyFontSans)
          backgroundColor(.transparent)
          borderRadius(borderRadiusPill)
          textDecoration(.none)
        }
        selector("&.tabs-full-width .tab-view") { flex(1) }
        selector("&.tabs-quiet .tab-view") {
          // 12 on every side of 16px type's 22px line, inside the 1px border: 48.
          padding(spacing12)
          boxSizing(.borderBox)
          fontSize(fontSizeMedium16)
          fontWeight(fontWeightNormal)
          lineHeight(lineHeightSmall22)
        }
        selector("&.tabs-solid .tab-view") {
          // 12 on every side of 16px type's 22px line, inside the 1px border: 48.
          padding(spacing12)
          fontSize(fontSizeMedium16)
          lineHeight(lineHeightSmall22)
        }
        selector("&.tabs-quiet .tab-view[data-active='true']") {
          cursor(.default)
          color(colorBase)
          fontWeight(fontWeightSemiBold)
        }
        // A tab's hover and press fills paint on a layer under the sliding
        // pill, its label over it: a tab hovered while the pill slides past
        // never covers the pill and clips its label (user, 2026-10-12).
        selector("&.tabs-solid .tab-view::before") {
          content("\"\"")
          position(.absolute)
          CSS.Property("inset", "calc(-1 * \(borderWidthBase.value))")
          zIndex(-1)
          borderRadius(borderRadiusPill)
          backgroundColor(backgroundColorTransparent)
          pointerEvents(.none)
          transition("background-color \(transitionDurationBase.value) \(transitionTimingFunctionSystem.value)")
          media(prefersReducedMotion(.reduce)) { transition(.none).important() }
        }
        selector("&.tabs-solid .tab-view[data-active='true']") {
          cursor(.default)
          color(colorOnSolid)
          backgroundColor(backgroundColorBlue)
          fontWeight(fontWeightSemiBold)
        }
        // Once the pill is placed it is the active tab's fill.
        selector("&.tabs-solid .tabs-list[data-sliding-pill='ready'] .tab-view[data-active='true']") {
          backgroundColor(backgroundColorTransparent)
        }
        selector("&.tabs-quiet .tab-view[data-active='false']") { color(colorSubtle) }
        selector("&.tabs-solid .tab-view[data-active='false']") { color(colorBlue) }
        selector("&.tabs-solid .tab-view:hover[data-active='false']") { color(colorBase) }
        selector("&.tabs-solid .tab-view:hover[data-active='false']::before") {
          backgroundColor(backgroundColorInteractiveSubtleHover)
        }
        selector("& .tab-view:focus-visible") {
          outline(borderWidthThick, .solid, borderColorBlueFocus)
          outlineOffset(px(-2))
        }
        selector("&.tabs-solid .tab-view[data-active='true']:focus-visible") {
          outline(borderWidthThick, .solid, colorOnSolid)
          outlineOffset(px(-4))
        }
        selector("&.tabs-solid .tab-view:active") {
          color(colorOnSolid)
        }
        selector("&.tabs-solid .tab-view:active:not(:focus-visible)") {
          outline(.none)
        }
        selector("&.tabs-solid .tab-view:active::before") { backgroundColor(backgroundColorBlue) }
        selector("& .tab-view.disabled", "& .tab-view[disabled]", "& .tab-view[aria-disabled='true']") {
          color(colorDisabled)
          cursor(cursorNotAllowed)
          pointerEvents(.none)
        }

        // Scroll buttons (only rendered for quiet variant)
        descendant(".tabs-scroll-button") {
          display(.none)
          alignItems(.center)
          justifyContent(.center)
          width(lineHeightSmall22)
          height(perc(100))
          padding(spacing8)
          backgroundColor(backgroundColorBase)
          border(.none)
          cursor(cursorBaseHover)
          flexShrink(0)
          color(colorBase)

          pseudoClass(.hover) {
            backgroundColor(backgroundColorInteractiveSubtleHover).important()
          }
          pseudoClass(.active) {
            backgroundColor(backgroundColorInteractiveSubtleActive).important()
          }
          pseudoClass(.disabled) {
            color(colorDisabled).important()
            cursor(cursorNotAllowed).important()
          }
        }
        descendant(".tabs-scroll-button[data-visible='true']") {
          display(.flex)
        }

        // Tab panels
        selector("&.tabs-bordered .tab-panel") { padding(spacing16) }
      }
    }
  }
#endif

// MARK: - Client-side hydration
#if CLIENT
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import WebAPIs
  import WebTypes

  // (Client-side hydration code unchanged—copied from original file)

  /// JavaScript TabsInstance handles hydration of one TabsView in the DOM.
  final class TabsInstance: @unchecked Sendable {
    private let tabsElement: DOM.Element
    private var tabButtons: [DOM.Element] = []
    private var tabPanels: [DOM.Element] = []
    private var scrollPrevButton: DOM.Element?
    private var scrollNextButton: DOM.Element?
    private var tabsList: DOM.Element?
    private var resizeHandle: Int32 = -1
    private var pillResizeHandle: Int32 = -1

    init(tabs: DOM.Element) {
      self.tabsElement = tabs
      // Scope queries to this TabsView so nested TabsViews do not hijack each
      // other's tabs, panels, or scroll buttons.
      self.tabsList = tabs.querySelectorAll(".tabs-list").first { $0.closest(".tabs-view")?.id == tabs.id }
      self.tabButtons =
        self.tabsList?.querySelectorAll(".tab-view").filter { $0.closest(".tabs-view")?.id == tabs.id } ?? []
      self.tabPanels = tabs.querySelectorAll(".tab-panel").filter { $0.closest(".tabs-view")?.id == tabs.id }
      self.scrollPrevButton = tabs.querySelectorAll("[\(data("scroll"))='prev']").first {
        $0.closest(".tabs-view")?.id == tabs.id
      }
      self.scrollNextButton = tabs.querySelectorAll("[\(data("scroll"))='next']").first {
        $0.closest(".tabs-view")?.id == tabs.id
      }

      bindEvents()
      updateScrollButtons()
      if let list = tabsList {
        resizeHandle = list.observeResize { [self] _, _ in
          guard self.tabsElement.isConnected else { return }
          self.updateScrollButtons()
        }
        if let pill = list.querySelector(":scope > .sliding-pill-view") {
          pillResizeHandle = SlidingPill.attach(pill, in: list) { list.querySelector(".tab-view[data-active='true']") }
        }
      }
      restoreOrSaveTabPreference()
    }

    private func restoreOrSaveTabPreference() {
      let lsKey = tabsElement.getAttribute(data("local-storage-key")) ?? ""
      guard !stringIsEmpty(lsKey) else { return }

      // Not a hardcoded "tab": Mission Control carries two tab sets, one per
      // room, and each names its own parameter.
      var param = tabsElement.getAttribute(data("query-param")) ?? ""
      if stringIsEmpty(param) { param = "tab" }

      // Split on "&" rather than hunting a byte offset: that needs the key's
      // length, and counting a String's characters is what drags Unicode
      // normalization into embedded WASM. It also anchors the match, so "tab="
      // can no longer be found inside "&othertab=".
      let key = "\(param)="
      var queryTab: String? = nil
      for pair in stringSplit(stringRemovePrefix(location.search, "?"), separator: "&") {
        if stringStartsWith(pair, key) {
          queryTab = decodeURIComponent(stringRemovePrefix(pair, key))
        }
      }

      if let tab = queryTab, !stringIsEmpty(tab) {
        if tabButtons.contains(where: { !isTabDisabled($0) && stringEquals($0.getAttribute(data("tab-name")) ?? "", tab) }) {
          localStorage.setItem(lsKey, tab)
        }
        return
      }

      guard let saved = localStorage.getItem(lsKey), !stringIsEmpty(saved) else { return }

      // The guard that matters: the saved tab may already BE the rendered one.
      // Without this, two tab sets on one page each navigate to restore
      // themselves, undoing the other, and the page ping-pongs forever.
      let active = tabsElement.getAttribute(data("active-tab")) ?? ""
      if stringEquals(active, saved) { return }

      for button in tabButtons {
        guard !isTabDisabled(button), stringEquals(button.getAttribute(data("tab-name")) ?? "", saved) else { continue }

        // Panel tabs switch in place; only link tabs need a page.
        guard let url = button.getAttribute(.href), !stringIsEmpty(url) else {
          selectTab(saved, setFocus: false)
          return
        }

        // Not that href: it was rendered with the SIBLING tab set's current
        // value baked in, so following it writes that value back as the
        // sibling's preference and quietly discards the one it had saved.
        // Restoring touches this set's own parameter and nothing else.
        let encodedSaved = encodeURIComponent(saved)
        var pairs: [String] = []
        var replaced = false
        for pair in stringSplit(stringRemovePrefix(location.search, "?"), separator: "&") {
          if stringIsEmpty(pair) { continue }
          if stringStartsWith(pair, key) {
            pairs.append(stringJoin([key, encodedSaved], separator: ""))
            replaced = true
          } else {
            pairs.append(pair)
          }
        }
        if !replaced { pairs.append(stringJoin([key, encodedSaved], separator: "")) }

        let hash = location.hash
        location.href = stringJoin([location.pathname, "?", stringJoin(pairs, separator: "&"), hash], separator: "")
        return
      }
    }

    private func bindEvents() {
      for button in tabButtons {
        _ = button.addEventListener(.click) { [self, button] (event: Event) in
          if self.isTabDisabled(button) { event.preventDefault(); return }
          if let href = button.getAttribute(.href), !stringIsEmpty(href) {
            if event.metaKey || event.ctrlKey || event.shiftKey || event.altKey || event.button != 0 {
              return
            }
          }
          guard let tabName = button.getAttribute(data("tab-name")) else { return }
          self.selectTab(tabName, setFocus: false)
        }

        _ = button.addEventListener(.keydown) { [self, button] (event: Event) in
          self.handleKeydown(event: event, currentButton: button)
        }
      }

      if let prevBtn = scrollPrevButton {
        _ = prevBtn.addEventListener(.click) { [self] _ in
          self.scrollTabs(direction: -1)
        }
      }

      if let nextBtn = scrollNextButton {
        _ = nextBtn.addEventListener(.click) { [self] _ in
          self.scrollTabs(direction: 1)
        }
      }

      if let list = tabsList {
        _ = list.addEventListener(.scroll) { [self] _ in
          self.updateScrollButtons()
        }
      }
    }

    private func selectTab(_ tabName: String, setFocus: Bool) {
      let lsKey = tabsElement.getAttribute(data("local-storage-key")) ?? ""
      if !stringIsEmpty(lsKey) {
        localStorage.setItem(lsKey, tabName)
      }

      for button in tabButtons {
        let isActive = stringEquals(button.getAttribute(data("tab-name")) ?? "", tabName)
        button.setAttribute(data("active"), isActive ? "true" : "false")

        if stringEquals(button.tagName, "A") {
          if isActive {
            button.setAttribute("aria-current", "page")
          } else {
            button.removeAttribute("aria-current")
          }
        } else {
          button.setAttribute(.ariaSelected, isActive ? true : false)
          button.setAttribute(.tabindex, isActive ? 0 : -1)
        }

        if isActive {
          _ = button.classList.add("tab-active")
          if setFocus { button.focus() }
        } else {
          _ = button.classList.remove("tab-active")
        }
      }

      for panel in tabPanels {
        if let panelName = panel.getAttribute(data("tab-panel")) {
          let shouldShow = stringEquals(panelName, tabName)
          if shouldShow {
            panel.removeAttribute(.hidden)
          } else {
            panel.setAttribute(.hidden, "")
          }
        }
      }

      tabsElement.setAttribute(data("active-tab"), tabName)

      // A link tab's pill glides while the next page loads; the click
      // navigates as it always did.
      if let list = tabsList, let pill = list.querySelector(":scope > .sliding-pill-view") {
        SlidingPill.place(
          pill, in: list, under: list.querySelector(".tab-view[data-active='true']"), animate: true)
      }

      let event = CustomEvent(type: "update:active", detail: tabName)
      tabsElement.dispatchEvent(event)
    }

    private func isTabDisabled(_ button: DOM.Element) -> Bool {
      button.hasAttribute("disabled") || stringEquals(button.getAttribute("aria-disabled") ?? "", "true")
    }

    private func flowAxis() -> TabsFlowAxis {
      let target = tabsList ?? tabsElement
      let style = window.getComputedStyle(target)
      return TabsFlowAxis(
        writingMode: style.getPropertyValue("writing-mode"),
        direction: style.getPropertyValue("direction")
      )
    }

    private func handleKeydown(event: Event, currentButton: DOM.Element) {
      let key = event.key
      guard let currentIndex = tabButtons.firstIndex(where: { $0.id == currentButton.id }) else { return }

      let axis = flowAxis()
      var targetIndex: Int?

      if let delta = axis.keyDelta(for: key) {
        for step in 1...tabButtons.count {
          let candidate = (currentIndex + delta * step + tabButtons.count * step) % tabButtons.count
          if !isTabDisabled(tabButtons[candidate]) {
            targetIndex = candidate
            break
          }
        }
      } else if stringEquals(key, "Home") {
        for i in 0..<tabButtons.count where !isTabDisabled(tabButtons[i]) {
          targetIndex = i
          break
        }
      } else if stringEquals(key, "End") {
        var i = tabButtons.count - 1
        while i >= 0 {
          if !isTabDisabled(tabButtons[i]) {
            targetIndex = i
            break
          }
          i -= 1
        }
      }

      if let index = targetIndex {
        event.preventDefault()
        let targetButton = tabButtons[index]
        if targetButton.hasAttribute("href") {
          targetButton.focus()
          return
        }
        guard let tabName = targetButton.getAttribute(data("tab-name")) else { return }
        selectTab(tabName, setFocus: true)
      }
    }

    private func scrollTabs(direction: Int) {
      guard let list = tabsList else { return }
      let delta = flowAxis().scrollDelta(direction: direction)
      list.scrollBy(x: delta.x, y: delta.y)
    }

    private func updateScrollButtons() {
      guard let list = tabsList,
        let prev = scrollPrevButton,
        let next = scrollNextButton
      else { return }

      let state = flowAxis().scrollState(
        scrollWidth: list.scrollWidth,
        clientWidth: list.clientWidth,
        scrollLeft: list.scrollLeft,
        scrollHeight: list.scrollHeight,
        clientHeight: list.clientHeight,
        scrollTop: list.scrollTop
      )

      if state.hasOverflow {
        prev.setAttribute(data("visible"), "true")
        next.setAttribute(data("visible"), "true")

        if state.canScrollPrev {
          prev.removeAttribute("disabled")
          prev.removeAttribute(data("disabled"))
        } else {
          prev.setAttribute("disabled", "")
          prev.setAttribute(data("disabled"), "")
        }

        if state.canScrollNext {
          next.removeAttribute("disabled")
          next.removeAttribute(data("disabled"))
        } else {
          next.setAttribute("disabled", "")
          next.setAttribute(data("disabled"), "")
        }
      } else {
        prev.setAttribute(data("visible"), "false")
        next.setAttribute(data("visible"), "false")
      }
    }

    fileprivate func pruneIfDisconnected() -> Bool {
      guard !tabsElement.isConnected else { return false }
      if let list = tabsList {
        if resizeHandle >= 0 { list.unobserveResize(resizeHandle) }
        if pillResizeHandle >= 0 { list.unobserveResize(pillResizeHandle) }
      }
      return true
    }
  }

  public class TabsHydration: @unchecked Sendable {
    public static nonisolated(unsafe) var instance: TabsHydration?
    private var instances: [TabsInstance] = []

    public init() {
      hydrateAllTabs()
    }

    public static func hydrateIfPresent() {
      if let instance {
        instance.hydrateAllTabs()
      } else if document.querySelector(".tabs-view") != nil {
        instance = TabsHydration()
      }
    }

    private func hydrateAllTabs() {
      instances.removeAll { $0.pruneIfDisconnected() }
      let allTabs = document.querySelectorAll(".tabs-view")

      for tabs in allTabs {
        guard !tabs.hasAttribute("data-tabs-hydrated") else { continue }
        tabs.setAttribute(data("tabs-hydrated"), "true")
        let instance = TabsInstance(tabs: tabs)
        instances.append(instance)
      }
    }
  }
#endif
