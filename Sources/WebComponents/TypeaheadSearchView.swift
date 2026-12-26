import EmbeddedSwiftUtilities

/// Tracks query ownership, request generation, and active option selection for
/// TypeaheadSearchView. Input edits synchronously invalidate any previous
/// results and reject clicks, keyboard navigation, or late menu updates
/// belonging to an earlier query or generation.
public struct TypeaheadSearchState {
  public private(set) var currentQuery: String
  public private(set) var inputGeneration: Int = 0
  public private(set) var resultsQuery: String?
  public private(set) var resultsGeneration: Int
  public private(set) var selectedIndex: Int = -1
  public private(set) var isOpen: Bool

  public init(initialQuery: String = "", hasInitialResults: Bool = false, isOpen: Bool = false) {
    self.currentQuery = initialQuery
    self.resultsQuery = hasInitialResults ? initialQuery : nil
    self.resultsGeneration = hasInitialResults ? 0 : -1
    self.isOpen = isOpen
  }

  public mutating func onInput(_ query: String) {
    currentQuery = query
    inputGeneration += 1
    selectedIndex = -1
    isOpen = false
    resultsQuery = nil
    resultsGeneration = -1
  }

  public mutating func acceptMenuUpdate(
    originatingQuery: String?,
    liveQuery: String,
    itemCount: Int,
    originatingGeneration: Int? = nil
  ) -> Bool {
    currentQuery = liveQuery
    selectedIndex = -1
    guard itemCount > 0 else {
      isOpen = false
      resultsQuery = nil
      resultsGeneration = -1
      return true
    }
    if let originatingGeneration, originatingGeneration != inputGeneration {
      isOpen = false
      resultsQuery = nil
      resultsGeneration = -1
      return false
    }
    if let originatingQuery {
      guard stringEquals(originatingQuery, liveQuery) else {
        isOpen = false
        resultsQuery = nil
        resultsGeneration = -1
        return false
      }
      resultsQuery = originatingQuery
    } else {
      resultsQuery = liveQuery
    }
    resultsGeneration = inputGeneration
    isOpen = true
    return true
  }

  public func matchesResults(_ query: String) -> Bool {
    guard resultsGeneration == inputGeneration else { return false }
    if case .some(let resultsQuery) = resultsQuery {
      return stringEquals(resultsQuery, query)
    }
    return false
  }

  public mutating func setOpen(_ open: Bool) {
    isOpen = open
    if !open {
      selectedIndex = -1
    }
  }

  public mutating func dismiss() {
    isOpen = false
    selectedIndex = -1
  }

  public func canSelect(
    index: Int,
    liveQuery: String,
    itemCount: Int,
    itemQuery: String? = nil,
    itemGeneration: Int? = nil
  ) -> Bool {
    guard isOpen, index >= 0, index < itemCount, matchesResults(liveQuery) else {
      return false
    }
    if case .some(let iq) = itemQuery {
      guard stringEquals(iq, liveQuery) else { return false }
    }
    if let ig = itemGeneration {
      guard ig == inputGeneration else { return false }
    }
    return true
  }

  public mutating func moveSelection(delta: Int, itemCount: Int, liveQuery: String) -> Bool {
    guard itemCount > 0, matchesResults(liveQuery) else {
      selectedIndex = -1
      isOpen = false
      return false
    }
    let reopened = !isOpen
    if reopened {
      isOpen = true
    }
    if delta > 0 {
      if selectedIndex < itemCount - 1 {
        selectedIndex += 1
        return true
      }
    } else if delta < 0 {
      if selectedIndex >= 0 {
        selectedIndex -= 1
        return true
      }
    }
    return reopened
  }

  public func selectedIndexForSubmit(liveQuery: String, itemCount: Int) -> Int? {
    guard isOpen, selectedIndex >= 0, selectedIndex < itemCount, matchesResults(liveQuery) else {
      return nil
    }
    return selectedIndex
  }

  public mutating func clearSelection() {
    selectedIndex = -1
  }

  public mutating func reset() {
    currentQuery = ""
    inputGeneration += 1
    selectedIndex = -1
    isOpen = false
    resultsQuery = nil
    resultsGeneration = -1
  }
}

/// Explicit search status states rendered in `.typeahead-search-status`
/// outside the `[role="listbox"]` results menu (never as pseudo-options).
enum TypeaheadSearchStatus: Sendable, Equatable {
  case idle
  case pending
  case results(Int)
  case empty
  case error

  static func == (lhs: TypeaheadSearchStatus, rhs: TypeaheadSearchStatus) -> Bool {
    switch (lhs, rhs) {
    case (.idle, .idle), (.pending, .pending), (.empty, .empty), (.error, .error):
      return true
    case (.results(let a), .results(let b)):
      return a == b
    default:
      return false
    }
  }

  var dataStatus: String {
    switch self {
    case .idle: return "idle"
    case .pending: return "pending"
    case .results: return "results"
    case .empty: return "empty"
    case .error: return "error"
    }
  }

  var message: String {
    switch self {
    case .idle:
      return ""
    case .pending:
      return "Searching…"
    case .results(let count):
      return count == 1 ? "1 result" : stringJoin([intToString(count), " results"], separator: "")
    case .empty:
      return "No matching results."
    case .error:
      return "Search failed."
    }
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

  /// TypeaheadSearch is a search input that provides a menu of options based on the current search query.
  public struct TypeaheadSearchView: HTMLContent {
    public struct SearchResult: Sendable {
      public let value: String
      public let label: String
      public let description: String?
      public let url: String?
      public let thumbnail: String?

      public init(
        value: String,
        label: String,
        description: String? = nil,
        url: String? = nil,
        thumbnail: String? = nil
      ) {
        self.value = value
        self.label = label
        self.description = description
        self.url = url
        self.thumbnail = thumbnail
      }
    }

    let id: String
    let formAction: String
    let searchResults: [SearchResult]
    let useButton: Bool
    let buttonLabel: String
    let initialInputValue: String
    let searchFooterUrl: String
    let highlightQuery: Bool
    let showThumbnail: Bool
    let autoExpandWidth: Bool
    let visibleItemLimit: Int?
    let showEmptyQueryResults: Bool
    let placeholder: String
    let searchEndpoint: String
    let searchIcon: Bool
    let `class`: String

    public init(
      id: String,
      formAction: String,
      searchResults: [SearchResult] = [],
      useButton: Bool = false,
      buttonLabel: String = "",
      initialInputValue: String = "",
      searchFooterUrl: String = "",
      highlightQuery: Bool = false,
      showThumbnail: Bool = false,
      autoExpandWidth: Bool = false,
      visibleItemLimit: Int? = nil,
      showEmptyQueryResults: Bool = false,
      placeholder: String = "",
      searchEndpoint: String = "",
      searchIcon: Bool = false,
      class: String = ""
    ) {
      self.id = id
      self.formAction = formAction
      self.searchResults = searchResults
      self.useButton = useButton
      self.buttonLabel = buttonLabel.isEmpty ? "Search" : buttonLabel
      self.initialInputValue = initialInputValue
      self.searchFooterUrl = searchFooterUrl
      self.highlightQuery = highlightQuery
      self.showThumbnail = showThumbnail
      self.autoExpandWidth = autoExpandWidth
      self.visibleItemLimit = visibleItemLimit
      self.showEmptyQueryResults = showEmptyQueryResults
      self.placeholder = placeholder
      self.searchEndpoint = searchEndpoint
      self.searchIcon = searchIcon
      self.`class` = `class`
    }

    public func build() -> DOM.Node {
      let showMenu = !searchResults.isEmpty || showEmptyQueryResults
      let visibleResults =
        if let limit = visibleItemLimit {
          Array(searchResults.prefix(limit))
        } else {
          searchResults
        }
      let listboxID = "\(id)-listbox"

      return div {
        form {
          div {
            SearchInputView(
              modelValue: initialInputValue,
              useButton: useButton,
              clearable: true,
              buttonLabel: buttonLabel,
              searchIcon: searchIcon,
              placeholder: placeholder,
              inputAttributes: [
                ("role", "combobox"),
                ("aria-autocomplete", "list"),
                ("aria-controls", listboxID),
                ("aria-expanded", "false"),
              ]
            )
          }
          .class("typeahead-search-input-wrapper")

          div {
            if showMenu {
              MenuView(
                menuItems: visibleResults.map { result in
                  MenuItemView.MenuItemData(
                    value: result.value,
                    label: result.label,
                    description: result.description,
                    thumbnail: showThumbnail ? result.thumbnail : nil
                  )
                }
                  + (searchFooterUrl.isEmpty
                    ? []
                    : [
                      MenuItemView.MenuItemData(
                        value: "search-footer",
                        label: "Search for \"\(initialInputValue)\""
                      )
                    ]),
                selected: [],
                showThumbnail: showThumbnail
              )
            }
          }
          .id(listboxID)
          .class("typeahead-search-menu")
          .role(.listbox)
          .ariaLabel("Search results")
          .data("open", false)
          .hidden(!showMenu)

          div {}
            .id("\(id)-status")
            .class("typeahead-search-status")
            .role(.status)
            .ariaLive(.polite)
            .setAttribute("aria-atomic", "true")
            .data("status", TypeaheadSearchStatus.idle.dataStatus)
        }
        .id(id)
        .action(formAction)
        .method(.get)
        .class("typeahead-search-form")
      }
      .class(
        `class`.isEmpty
          ? (showThumbnail
            ? (autoExpandWidth
              ? "typeahead-search-view typeahead-search-show-thumbnail typeahead-search-auto-expand-width"
              : "typeahead-search-view typeahead-search-show-thumbnail") : "typeahead-search-view")
          : (showThumbnail
            ? (autoExpandWidth
              ? "typeahead-search-view typeahead-search-show-thumbnail typeahead-search-auto-expand-width \(`class`)"
              : "typeahead-search-view typeahead-search-show-thumbnail \(`class`)")
            : "typeahead-search-view \(`class`)")
      )
      .setAttribute(data("show-empty-query"), showEmptyQueryResults)
      .setAttribute(data("highlight-query"), highlightQuery)
      .style {
        selector("&") {
          position(.relative)
          width(perc(100))
          fontFamily(typographyFontSans)
          display(.flex)
          flexDirection(.column)
          gap(spacing8)
        }
        descendant(".typeahead-search-form") {
          display(.flex)
          flexDirection(.column)
          gap(spacing8)
          position(.relative)
          width(perc(100))
        }
        descendant(".typeahead-search-input-wrapper") {
          position(.relative)
          width(perc(100))
        }
        // Only where the width expands beside a thumbnail: both classes
        // are on the root.
        selector("&.typeahead-search-show-thumbnail.typeahead-search-auto-expand-width .typeahead-search-input-wrapper") {
          transition(transitionPropertyBase, transitionDurationBase, transitionTimingFunctionSystem)
        }
        descendant(".typeahead-search-menu") {
          display(.none)
          flexDirection(.column)
          gap(spacing8)
          maxHeight(calc(dvh(100) - px(213)))
          overflowY(.auto)
        }
        descendant(".typeahead-search-menu[data-open='true']") {
          display(.flex)
        }
        descendant(".typeahead-search-menu[data-open='false']") {
          display(.none)
        }
        descendant(".typeahead-search-menu[hidden]") {
          display(.none)
        }
        descendant(".typeahead-search-status") {
          display(.flex)
          alignItems(.center)
          justifyContent(.flexStart)
          flexWrap(.wrap)
          gap(spacing12)
          padding(spacing8)
          fontFamily(typographyFontSans)
          fontSize(fontSizeMedium16)
          lineHeight(lineHeightSmall22)
          color(colorSubtle)
        }
        descendant(".typeahead-search-status[data-status='error']") {
          color(colorRed)
        }
        // Keep the live status region mounted in the accessibility tree while
        // occupying zero visual space in idle and loaded-results states.
        selector(
          "& .typeahead-search-status[data-status='idle']",
          "& .typeahead-search-status[data-status='results']"
        ) {
          position(.absolute)
          width(px(1))
          height(px(1))
          margin(px(-1))
          padding(0)
          overflow(.hidden)
          clip(rect(px(0), px(0), px(0), px(0)))
          whiteSpace(.nowrap)
          borderWidth(0)
        }
        descendant(".typeahead-search-pending") {
          padding(spacing12)
          color(colorSubtle)
          fontSize(fontSizeMedium16)
        }
        descendant(".typeahead-search-no-results") {
          padding(spacing12)
          color(colorSubtle)
          fontSize(fontSizeMedium16)
          textAlign(.center)
        }
        descendant(".menu-item-view[aria-selected='true']") {
          backgroundColor(backgroundColorBlueSubtle)
          border(borderWidthBase, .solid, borderColorBlue)
          outline(borderWidthBase, .solid, borderColorBlue)
          outlineOffset(px(-2))
        }
        descendant(".menu-item-view[aria-selected='true'] .menu-item-label") {
          color(colorBlue)
        }
        selector(".menu-item-view[aria-selected='true'] .menu-item-pos", ".menu-item-view[aria-selected='true'] .menu-item-description") {
          color(colorBase)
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

  private class TypeaheadSearchInstance: @unchecked Sendable {
    private var typeaheadSearchElement: DOM.Element
    private var formElement: DOM.Element?
    private var inputElement: DOM.Element?
    private var inputViewElement: DOM.Element?
    private var menuElement: DOM.Element?
    private var statusElement: DOM.Element?
    private var menuItems: [DOM.Element] = []
    private var debounceTimer: Int32?
    private var state: TypeaheadSearchState
    private var highlightQuery: Bool = false

    init(typeaheadSearch: DOM.Element) {
      self.typeaheadSearchElement = typeaheadSearch
      self.formElement = typeaheadSearch.querySelector(".typeahead-search-form")
      self.inputElement = typeaheadSearch.querySelector(".search-input")
      self.inputViewElement = typeaheadSearch.querySelector(".search-input-view")
      self.menuElement = typeaheadSearch.querySelector(".typeahead-search-menu")
      self.statusElement = typeaheadSearch.querySelector(".typeahead-search-status")
      if let attr = typeaheadSearch.getAttribute(data("highlight-query")) {
        self.highlightQuery = stringEquals(attr, "true")
      }

      if let menu = menuElement {
        self.menuItems = Array(menu.querySelectorAll(".menu-item-view"))
      }

      let initialQuery = (self.inputElement as? HTML.HTMLInputElement)?.value ?? ""
      self.state = TypeaheadSearchState(
        initialQuery: initialQuery,
        hasInitialResults: !self.menuItems.isEmpty
      )
      typeaheadSearch.setAttribute(data("input-generation"), intToString(self.state.inputGeneration))
      if !self.menuItems.isEmpty {
        let genStr = intToString(self.state.resultsGeneration)
        self.menuElement?.setAttribute(data("results-query"), initialQuery)
        self.menuElement?.setAttribute(data("results-generation"), genStr)
        for item in self.menuItems {
          item.setAttribute(data("results-query"), initialQuery)
          item.setAttribute(data("results-generation"), genStr)
        }
      }

      let initialOpen = stringEquals(self.menuElement?.getAttribute(data("open")) ?? "", "true")
      self.state.setOpen(initialOpen)
      syncExpanded(initialOpen)

      bindEvents()
    }

    private func liveInputValue() -> String {
      (inputElement as? HTML.HTMLInputElement)?.value ?? state.currentQuery
    }

    private func clearRenderedResults() {
      if let menu = menuElement {
        menu.innerHTML = ""
        menu.removeAttribute(data("results-query"))
        menu.removeAttribute(data("results-generation"))
      }
      menuItems = []
      updateMenuItemStates()
      hideMenu()
    }

    private func clearStatus() {
      if statusElement == nil {
        statusElement = typeaheadSearchElement.querySelector(".typeahead-search-status")
      }
      guard let status = statusElement else { return }
      let children = status.querySelectorAll(":scope > *")
      status.innerHTML = ""
      for child in children {
        child.forgetIfDetached()
      }
      status.setAttribute(data("status"), TypeaheadSearchStatus.idle.dataStatus)
    }

    private func bindEvents() {
      if let input = inputElement {
        _ = input.addEventListener(.input) { [self] (_: Event) in
          self.handleInput()
        }
      }

      if let view = inputViewElement {
        // Listen for submit-click from SearchInputInstance
        _ = view.addEventListener("submit-click") { [self] (_: Event) in
          self.handleSubmit()
        }

        // Listen for arrow navigation from SearchInputInstance
        _ = view.addEventListener("arrow-down") { [self] (_: Event) in
          self.handleKeydown(key: "ArrowDown")
        }

        _ = view.addEventListener("arrow-up") { [self] (_: Event) in
          self.handleKeydown(key: "ArrowUp")
        }

        _ = view.addEventListener("escape-key") { [self] (_: Event) in
          self.handleKeydown(key: "Escape")
        }
      }

      // Only the arrow keys make a row the active one: a hovered row is a
      // hovered link, and a hover that set it stayed lit after the pointer
      // left. Delegate clicks on the view so menu updates never double-bind.
      _ = typeaheadSearchElement.addEventListener(.click) { [self] (event: Event) in
        guard let target = event.target, let item = target.closest(".menu-item-view") else { return }
        for (index, candidate) in self.menuItems.enumerated() where candidate.id == item.id {
          self.selectResult(index: index)
          break
        }
      }

      if let form = formElement {
        _ = form.addEventListener(.submit) { [self] event in
          event.preventDefault()
          event.stopPropagation()
          self.handleSubmit()
        }
      }

      // Listen for menu updates from manual DOM manipulation (e.g. via SearchMenuView)
      _ = typeaheadSearchElement.addEventListener("typeahead-menu-updated") { [self] (event: Event) in
        self.handleMenuUpdate(event: event)
      }

      // Synchronize dismissal/reopen driven by parent overlays (e.g. outside clicks in SearchMenuView)
      _ = typeaheadSearchElement.addEventListener("typeahead-menu-dismissed") { [self] _ in
        self.dismissMenu()
      }
      _ = typeaheadSearchElement.addEventListener("typeahead-menu-reopened") { [self] _ in
        if !self.menuItems.isEmpty && self.state.matchesResults(self.liveInputValue()) && self.isMenuCurrentlyOpen() {
          self.state.setOpen(true)
        }
      }

      // Unified reset from parent overlays (e.g. SearchMenuView close)
      _ = typeaheadSearchElement.addEventListener("search-reset") { [self] (event: Event) in
        self.handleReset(event: event)
      }
    }

    private func handleReset(event: Event) {
      if let timer = debounceTimer {
        clearTimeout(timer)
        debounceTimer = nil
      }
      state.reset()
      typeaheadSearchElement.setAttribute(data("input-generation"), intToString(state.inputGeneration))
      clearRenderedResults()
      clearStatus()

      let detail = jsonStringLiteral(event.detail) ?? event.detail
      let shouldBlur = stringEquals(detail, "blur")
      if let view = inputViewElement, event.target?.id != view.id {
        if stringEquals(view.getAttribute(data("standalone")) ?? "true", "true") {
          view.dispatchEvent(CustomEvent(type: "search-reset", detail: detail))
        } else {
          (inputElement as? HTML.HTMLInputElement)?.value = ""
          (view.querySelector(".search-input-clear-button") as? HTML.HTMLButtonElement)?.disabled = true
          if shouldBlur { inputElement?.blur() }
        }
      } else if inputViewElement == nil {
        (inputElement as? HTML.HTMLInputElement)?.value = ""
        if shouldBlur { inputElement?.blur() }
      }
    }

    private func handleMenuUpdate(event: Event) {
      // Drawn with no results, the view has no menu; whoever fills it in
      // (SearchMenuHydration) adds one, found here, or the arrow keys moved
      // through nothing.
      if menuElement == nil {
        menuElement = typeaheadSearchElement.querySelector(".typeahead-search-menu")
      }
      guard let menu = menuElement else {
        menuItems = []
        state.clearSelection()
        syncExpanded(false)
        updateMenuItemStates()
        return
      }
      let items = Array(menu.querySelectorAll(".menu-item-view"))
      let liveQuery = liveInputValue()
      if items.isEmpty && stringIsEmpty(liveQuery) {
        if let timer = debounceTimer {
          clearTimeout(timer)
          debounceTimer = nil
        }
        if !stringIsEmpty(state.currentQuery) {
          state.onInput("")
          typeaheadSearchElement.setAttribute(data("input-generation"), intToString(state.inputGeneration))
        }
      }
      let originatingQuery: String?
      if let attr = menu.getAttribute(data("results-query")) {
        originatingQuery = attr
      } else {
        let rawDetail = event.detail
        if !stringIsEmpty(rawDetail) && !stringEquals(rawDetail, "{}") {
          originatingQuery = rawDetail
        } else {
          originatingQuery = nil
        }
      }
      let originatingGeneration = parseInt(menu.getAttribute(data("results-generation")) ?? "")

      guard state.acceptMenuUpdate(
        originatingQuery: originatingQuery,
        liveQuery: liveQuery,
        itemCount: items.count,
        originatingGeneration: originatingGeneration
      ) else {
        clearRenderedResults()
        return
      }

      self.menuItems = items
      if !items.isEmpty {
        let resultQuery = state.resultsQuery ?? liveQuery
        let genStr = intToString(state.resultsGeneration)
        menu.setAttribute(data("results-query"), resultQuery)
        menu.setAttribute(data("results-generation"), genStr)
        for item in items {
          item.setAttribute(data("results-query"), resultQuery)
          item.setAttribute(data("results-generation"), genStr)
        }
      } else {
        menu.removeAttribute(data("results-query"))
        menu.removeAttribute(data("results-generation"))
      }
      // Show menu if we have items
      if !menuItems.isEmpty {
        showMenu()
      } else {
        hideMenu()
      }
      let isOpen = stringEquals(menu.getAttribute(data("open")) ?? "", "true")
      syncExpanded(isOpen)
      updateMenuItemStates()
    }

    private func handleInput() {
      guard let input = inputElement else { return }
      let newValue = (input as? HTML.HTMLInputElement)?.value ?? ""

      if let timer = debounceTimer {
        clearTimeout(timer)
        debounceTimer = nil
      }

      let hadQuery = !stringIsEmpty(state.currentQuery)
      // Synchronously invalidate rendered options, active selection, and
      // request generation before debounce so stale rows can never be clicked
      // or selected with keyboard during the 250ms debounce window.
      state.onInput(newValue)
      let scheduledGeneration = state.inputGeneration
      typeaheadSearchElement.setAttribute(data("input-generation"), intToString(scheduledGeneration))
      clearRenderedResults()
      clearStatus()
      typeaheadSearchElement.dispatchEvent(CustomEvent(type: "typeahead-input-changed", detail: newValue))

      // Clear immediately when input is emptied (backspace or Clear button)
      if stringIsEmpty(newValue) {
        if hadQuery { emitInputEvent() } else { hideMenu() }
        return
      }

      debounceTimer = setTimeout(250) { [self] in
        self.debounceTimer = nil
        guard self.typeaheadSearchElement.isConnected,
          self.state.inputGeneration == scheduledGeneration,
          stringEquals(self.liveInputValue(), self.state.currentQuery)
        else { return }
        self.emitInputEvent()
      }
    }

    private func emitInputEvent() {
      let query = state.currentQuery
      let event = CustomEvent(type: "typeahead-input", detail: query)
      typeaheadSearchElement.dispatchEvent(event)

      // Show/hide menu based on query and actual matching items present
      if stringIsEmpty(query) {
        let showEmptyAttr = typeaheadSearchElement.getAttribute(data("show-empty-query")) ?? "false"
        let showEmptyQuery = stringEquals(showEmptyAttr, "true")
        if showEmptyQuery && !menuItems.isEmpty && state.matchesResults(query) {
          showMenu()
        } else {
          hideMenu()
        }
      } else if !menuItems.isEmpty && state.matchesResults(query) {
        showMenu()
      } else {
        hideMenu()
      }
    }

    private func isMenuCurrentlyOpen() -> Bool {
      guard let menu = menuElement else { return false }
      if menu.hasAttribute("hidden") { return false }
      return stringEquals(menu.getAttribute(data("open")) ?? "false", "true")
    }

    private func handleKeydown(key: String) {
      let liveQuery = liveInputValue()
      if stringEquals(key, "ArrowDown") {
        if !isMenuCurrentlyOpen() && state.isOpen {
          dismissMenu()
        }
        if state.moveSelection(delta: 1, itemCount: menuItems.count, liveQuery: liveQuery) {
          showMenu()
          updateMenuItemStates()
          scrollToSelected()
        }
      } else if stringEquals(key, "ArrowUp") {
        if !isMenuCurrentlyOpen() && state.isOpen {
          dismissMenu()
        }
        if state.moveSelection(delta: -1, itemCount: menuItems.count, liveQuery: liveQuery) {
          showMenu()
          updateMenuItemStates()
          scrollToSelected()
        }
      } else if stringEquals(key, "Enter") {
        if !isMenuCurrentlyOpen() && state.isOpen {
          dismissMenu()
        }
        if let index = state.selectedIndexForSubmit(liveQuery: liveQuery, itemCount: menuItems.count) {
          selectResult(index: index)
        }
      } else if stringEquals(key, "Escape") || stringEquals(key, "Esc") {
        if let timer = debounceTimer {
          clearTimeout(timer)
          debounceTimer = nil
        }
        dismissMenu()
      }
    }

    private func selectResult(index: Int) {
      guard typeaheadSearchElement.isConnected, index >= 0 && index < menuItems.count else { return }
      if !isMenuCurrentlyOpen() {
        dismissMenu()
        return
      }
      let item = menuItems[index]
      let liveQuery = liveInputValue()
      let itemQuery = item.getAttribute(data("results-query"))
      let itemGeneration = parseInt(item.getAttribute(data("results-generation")) ?? "")
      guard state.canSelect(
        index: index,
        liveQuery: liveQuery,
        itemCount: menuItems.count,
        itemQuery: itemQuery,
        itemGeneration: itemGeneration
      ) else { return }

      if let url = item.getAttribute(data("url")), !stringIsEmpty(url), LinkView.isSafeURL(url) {
        window.location.href = url
      }

      let value = item.getAttribute(data("value")) ?? ""
      let event = CustomEvent(type: "search-result-click", detail: value)
      typeaheadSearchElement.dispatchEvent(event)
    }

    private func handleSubmit() {
      if let timer = debounceTimer {
        clearTimeout(timer)
        debounceTimer = nil
      }
      let liveQuery = liveInputValue()
      if !isMenuCurrentlyOpen() && state.isOpen {
        dismissMenu()
      }
      if !stringEquals(liveQuery, state.currentQuery) {
        state.onInput(liveQuery)
        updateMenuItemStates()
      }
      if let index = state.selectedIndexForSubmit(liveQuery: liveQuery, itemCount: menuItems.count) {
        selectResult(index: index)
      } else {
        // Never reuse the native DOM "submit" event name: a bubbling form
        // SubmitEvent lacks CustomEvent.detail and would fall back to the WASM
        // callback ID in listeners on the typeahead wrapper.
        let event = CustomEvent(type: "typeahead-submit", detail: liveQuery)
        typeaheadSearchElement.dispatchEvent(event)
      }
    }

    private func syncExpanded(_ expanded: Bool) {
      inputElement?.setAttribute("aria-expanded", expanded ? "true" : "false")
      if !expanded {
        inputElement?.removeAttribute("aria-activedescendant")
      }
    }

    private func showMenu() {
      guard let menu = menuElement else { return }
      state.setOpen(true)
      menu.removeAttribute("hidden")
      menu.setAttribute(data("open"), true)
      syncExpanded(true)
    }

    private func dismissMenu() {
      state.dismiss()
      updateMenuItemStates()
      if let menu = menuElement {
        menu.setAttribute(.hidden, "")
        menu.setAttribute(data("open"), false)
      }
      syncExpanded(false)
    }

    private func hideMenu() {
      dismissMenu()
    }

    private func updateMenuItemStates() {
      let activeIndex = state.selectedIndex
      var activeID = ""
      for (index, item) in menuItems.enumerated() {
        if index == activeIndex {
          _ = item.classList.add("menu-item-selected")
          item.setAttribute(.ariaSelected, true)
          activeID = item.getAttribute("id") ?? ""
        } else {
          _ = item.classList.remove("menu-item-selected")
          item.setAttribute(.ariaSelected, false)
        }
      }
      // The input keeps focus; the active row is named to assistive tech.
      if stringIsEmpty(activeID) {
        inputElement?.removeAttribute("aria-activedescendant")
      } else {
        inputElement?.setAttribute("aria-activedescendant", activeID)
      }
    }

    private func scrollToSelected() {
      let selectedIndex = state.selectedIndex
      guard selectedIndex >= 0 && selectedIndex < menuItems.count,
        let menu = menuElement
      else { return }

      let selectedItem = menuItems[selectedIndex]
      guard let menuRect = menu.getBoundingClientRect(),
        let itemRect = selectedItem.getBoundingClientRect()
      else { return }

      if itemRect.bottom > menuRect.bottom {
        menu.scrollTop = menu.scrollTop + (itemRect.bottom - menuRect.bottom)
      } else if itemRect.top < menuRect.top {
        menu.scrollTop = menu.scrollTop - (menuRect.top - itemRect.top)
      }
    }
    fileprivate var isConnected: Bool { typeaheadSearchElement.isConnected }
  }

  public class TypeaheadSearchHydration: @unchecked Sendable {
    public static nonisolated(unsafe) var instance: TypeaheadSearchHydration?
    private var instances: [TypeaheadSearchInstance] = []

    public init() {
      hydrateAllTypeaheadSearches()
    }

    public static func hydrateIfPresent() {
      guard document.querySelector(".typeahead-search-view") != nil else { return }
      if let instance {
        instance.hydrateAllTypeaheadSearches()
      } else {
        instance = TypeaheadSearchHydration()
      }
    }

    private func hydrateAllTypeaheadSearches() {
      instances.removeAll { !$0.isConnected }
      let allTypeaheadSearches = document.querySelectorAll(".typeahead-search-view")

      for typeaheadSearch in allTypeaheadSearches {
        guard !typeaheadSearch.hasAttribute("data-typeahead-hydrated") else { continue }
        typeaheadSearch.setAttribute(data("typeahead-hydrated"), "true")
        let instance = TypeaheadSearchInstance(typeaheadSearch: typeaheadSearch)
        instances.append(instance)
      }
    }
  }
#endif
