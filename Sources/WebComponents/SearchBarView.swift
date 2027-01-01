import EmbeddedSwiftUtilities

/// Tracks query generation, open intent, and active selection for SearchBarView
/// so input edits synchronously invalidate in-flight requests and Escape or
/// outside dismissal can never be undone by a late response.
struct SearchBarState {
  private(set) var sequence: Int = 0
  private(set) var currentQuery: String = ""
  private(set) var resultsQuery: String? = nil
  private(set) var wantOpen: Bool = false
  private(set) var isOpen: Bool = false
  var activeIndex: Int = -1

  /// Synchronously invalidates prior results and any in-flight request on input.
  mutating func onInput(_ query: String) -> Int {
    sequence += 1
    currentQuery = query
    resultsQuery = nil
    activeIndex = -1
    isOpen = false
    wantOpen = !stringIsEmpty(query)
    return sequence
  }

  /// Dismisses the dropdown and invalidates any pending or in-flight search.
  mutating func dismiss() -> Int {
    sequence += 1
    wantOpen = false
    isOpen = false
    activeIndex = -1
    return sequence
  }

  /// Starts a debounced fetch only when open intent still holds for `liveQuery`.
  mutating func beginFetch(liveQuery: String, expectedSequence: Int) -> Int? {
    guard expectedSequence == sequence, wantOpen, !stringIsEmpty(liveQuery) else {
      return nil
    }
    sequence += 1
    currentQuery = liveQuery
    return sequence
  }

  /// Accepts a response only when connected, still current, still wanting to be open,
  /// and still matching the live input.
  mutating func acceptResponse(
    query: String,
    sequence asked: Int,
    liveQuery: String,
    isConnected: Bool,
    resultCount: Int
  ) -> Bool {
    guard isConnected, asked == sequence, wantOpen, stringEquals(liveQuery, query) else {
      return false
    }
    resultsQuery = resultCount > 0 ? query : nil
    isOpen = resultCount > 0
    activeIndex = -1
    return true
  }

  /// Clears stale results if the current request fails.
  mutating func failResponse(sequence asked: Int, isConnected: Bool) -> Bool {
    guard isConnected, asked == sequence else { return false }
    resultsQuery = nil
    isOpen = false
    activeIndex = -1
    return true
  }

  func matchesResults(_ liveQuery: String) -> Bool {
    guard !stringIsEmpty(liveQuery) else { return false }
    if case .some(let rq) = resultsQuery {
      return stringEquals(rq, liveQuery)
    }
    return false
  }

  mutating func reopenIfMatching(liveQuery: String, resultCount: Int) -> Bool {
    guard resultCount > 0, matchesResults(liveQuery) else { return false }
    wantOpen = true
    isOpen = true
    return true
  }
}

#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import Foundation
  import DOMBuilder
  import HTMLBuilder
  import WebTypes

  public struct SearchBarView: HTMLContent {
    let inSidebar: Bool
    let openDialog: Bool
    let `class`: String
    let placeholder: String
    let ariaLabel: String
    let searchField: String
    let searchEndpoint: String
    let resultUrlBase: String
    let value: String
    /// Whether typing offers records in a menu under the input. Without
    /// them the bar is a plain field of its form: the button submits it, as
    /// Enter does, and the page may act on what is typed (the records
    /// pages' sidebar filters their table as it is typed).
    let suggestions: Bool

    public init(
      inSidebar: Bool = false,
      openDialog: Bool = false,
      class: String = "",
      placeholder: String = "Search",
      ariaLabel: String = "Search",
      searchField: String = "q",
      searchEndpoint: String = "/api/search",
      resultUrlBase: String = "/results",
      value: String = "",
      suggestions: Bool = true
    ) {
      self.suggestions = suggestions
      self.inSidebar = inSidebar
      self.openDialog = openDialog
      self.class = `class`
      self.placeholder = placeholder
      self.ariaLabel = ariaLabel
      self.searchField = searchField
      self.searchEndpoint = searchEndpoint
      self.resultUrlBase = resultUrlBase
      self.value = value
    }

    /// Binary compatibility for already-compiled callers during incremental builds.
    /// New callers use the initializer above; placement-specific rules belong to
    /// explicit root classes such as `.home`, not an unscoped rule builder.
    @available(*, deprecated, message: "Use an explicit SearchBarView root class instead.")
    public init(
      inSidebar: Bool = false,
      openDialog: Bool = false,
      class: String = "",
      placeholder: String = "Search",
      ariaLabel: String = "Search",
      searchField: String = "q",
      searchEndpoint: String = "/api/search",
      resultUrlBase: String = "/results",
      value: String = "",
      @CSSBuilder style: () -> [CSSOM.CSSRule]
    ) {
      self.init(
        inSidebar: inSidebar,
        openDialog: openDialog,
        class: `class`,
        placeholder: placeholder,
        ariaLabel: ariaLabel,
        searchField: searchField,
        searchEndpoint: searchEndpoint,
        resultUrlBase: resultUrlBase,
        value: value
      )
    }

    public func build() -> DOM.Node {
      // Its suggestions are drawn on the client, each named by a
      // BreadcrumbLabelView: built here so the page links its style sheet.
      if suggestions { _ = BreadcrumbLabelView(context: "", text: "").build() }
      return div {
        if openDialog {
          button {
            span { placeholder }
              .class("search-bar-trigger-text")
            span {
              SearchIconView(size: lineHeightSmall22)
            }
            .class("search-bar-trigger-icon")
            .ariaHidden(true)
          }
          .type(.button)
          .class("search-bar-trigger")
          .data("search-trigger", "true")
          .ariaHaspopup("dialog")
          .ariaLabel(ariaLabel)
        } else {
          input()
            .type(.search)
            .name(searchField)
            .value(value)
            .dir("auto")
            .class("search-bar-input")
            .placeholder(placeholder)
            .ariaLabel(ariaLabel)
            .autocomplete(.off)
            .data("search-input", true)
            .data("search-trigger", "false")
            .data("search-field", searchField)
            .data("search-endpoint", searchEndpoint)
            .data("result-url-base", resultUrlBase)
            // A long query fades at rest (`edgeFadeView(control:input:)`).
            .data("edge-fade-view", true)

          button {
            SearchIconView(size: lineHeightSmall22)
          }
          .type(suggestions ? .button : .submit)
          .class("search-bar-button")
          .ariaLabel("Search")
          .data("search-button", true)
          .data("search-trigger", "false")

          // Dropdown
          if suggestions {
            div {
              ul {
                // Results dynamically inserted by client (WASM hydration)
                // li.search-bar-suggestion-item
                //   a.search-bar-suggestion-link
                //     span.search-bar-suggestion-text (language › title)
                //     span.search-bar-suggestion-detail (class › voice names › homograph, by the clash rule)
                // Styles applied directly via WebAPIs DSL in render() below
              }
              .class("search-bar-suggestions")
              .role(.listbox)
            }
            .class("search-bar-dropdown")
            .data("search-dropdown", true)
            .data("open", false)
          }
        }
      }
      .class(buildClass())
      .data("search-container", true)
      .data("suggestions", openDialog ? false : suggestions)
      .style {
        selector("&") {
          display(.flex)
          alignItems(.center)
          position(.relative)
          width(perc(100))
          maxWidth(perc(100))
          flex(1)
          boxSizing(.borderBox)
          // Its fades at rest, as SearchInputView's: the input's ground,
          // inside its border and its padding at each side, the search
          // button's room at the end (EdgeFadeView.swift).
          customProperty("--edge-fade-ground", backgroundColorBase)
          customProperty("--edge-fade-inset-start", "calc(\(borderWidthBase.value) + \(spacing12.value))")
          customProperty(
            "--edge-fade-inset-end",
            "calc(\(borderWidthBase.value) + \(spacing12.value) + \(lineHeightSmall22.value) + \(spacing8.value))")
        }
        selector("&:has(> .search-bar-input:disabled)") {
          customProperty("--edge-fade-ground", backgroundColorDisabled)
        }
        edgeFadeView(control: "&", input: ".search-bar-input")
        selector("&.home") {
          // Match the full-width input in SearchMenuView while preserving the
          // same responsive inline padding from ContainerView.
          width(perc(100))
          minWidth(0)
          maxWidth(.none)
          borderRadius(0)
        }
        // Sidebar: base radius; its type and inset are the main bar's.
        selector("&.in-sidebar .search-bar-input") {
          borderRadius(borderRadiusBase)
        }
        // Dialog-trigger button (HomeView's): styled identically to the inline
        // search input so the home bar matches the modal input it opens.
        descendant(".search-bar-trigger") {
          display(.flex)
          alignItems(.center)
          justifyContent(.spaceBetween)
          gap(spacing8)
          width(perc(100))
          maxWidth(perc(100))
          padding(spacing12)
          border(borderWidthBase, .solid, borderColorBase)
          borderRadius(borderRadiusBase)
          backgroundColor(backgroundColorBase)
          color(colorBase)
          fontFamily(typographyFontSans)
          fontSize(fontSizeMedium16)
          fontWeight(fontWeightNormal)
          lineHeight(lineHeightSmall22)
          textAlign(.start)
          boxSizing(.borderBox)
          cursor(.pointer)
          transition(.all, s(0.2), .easeInOut)

          pseudoClass(.active) {
            outline(.none)
          }

          pseudoClass(.focus) {
            outline(.none)
          }

          pseudoClass(.focusVisible) {
            backgroundColor(backgroundColorBase)
            color(colorBase)
            borderColor(borderColorBlueFocus)
            outline(borderWidthBase, .solid, borderColorBlueFocus)
            outlineOffset(px(0))
          }
        }
        descendant(".search-bar-trigger-text") {
          minWidth(0)
        }
        descendant(".search-bar-trigger-icon") {
          display(.inlineFlex)
          alignItems(.center)
          justifyContent(.center)
          flexShrink(0)
          width(lineHeightSmall22)
          height(lineHeightSmall22)
        }
        // Hoisted to the root stylesheet so StyleSheetEmitter emits rules for
        // both openDialog: true and openDialog: false from a single build.
        descendant(".search-bar-input") {
          border(borderWidthBase, .solid, borderColorBase)
          color(colorBase)
          fontFamily(typographyFontSans)
          borderRadius(borderRadiusBase)
          // A field's inset, 12 inside the border on every side, and at
          // the end the search button's room, as a text input's end icon.
          padding(spacing12)
          paddingInlineEnd(calc(spacing12 + lineHeightSmall22 + spacing8))
          width(perc(100))
          maxWidth(perc(100))
          lineHeight(lineHeightSmall22)
          fontWeight(fontWeightNormal)
          transition(.all, s(0.2), .easeInOut)
          // A field's text is 16px (user, 2026-10-08): smaller, iOS
          // Safari zooms the page as it is focused.
          fontSize(fontSizeMedium16)
          boxSizing(.borderBox)
          backgroundColor(backgroundColorBase)

          pseudoClass(.active) {
            outline(.none).important()
          }

          pseudoClass(.focus) {
            backgroundColor(backgroundColorBase)
            color(colorBase)
            borderColor(borderColorBlueFocus)
            outline(borderWidthBase, .solid, borderColorBlueFocus)
            outlineOffset(px(0))
          }

          pseudoElement(.placeholder) {
            color(colorBase).important()
          }
        }
        descendant(".search-bar-button") {
          position(.absolute)
          insetInlineEnd(0)
          top(perc(50))
          transform(translateY(perc(-50)))
          background(.transparent)
          border(.none)
          color(colorBase)
          // Its icon 12 inside the field's border, as tall as the field's
          // 22px line; the box is the icon's.
          marginInlineEnd(calc(borderWidthBase + spacing12))
          padding(0)
          display(.flex)
          alignItems(.center)
          justifyContent(.center)
          width(lineHeightSmall22)
          height(lineHeightSmall22)
          cursor(.pointer)
          transition(.all, s(0.2), .easeInOut)

          pseudoClass(.hover) {
            transform(translateY(perc(-50)), scale(1.02))
            backgroundColor(.transparent).important()
          }

          pseudoClass(.active) {
            transform(translateY(perc(-50)), scale(0.95))
            outline(.none)
          }

          pseudoClass(.focus) {
            outline(.none)
          }

          pseudoClass(.focusVisible) {
            outline(borderWidthBase, .solid, borderColorBlueFocus)
            outlineOffset(px(2))
            borderRadius(borderRadiusBase)
          }
        }
        media(maxWidth(maxWidthBreakpointPhoneNarrow)) {
          descendant(".search-bar-button") {
            paddingInlineStart(spacing8)
          }
        }
        // Under the input, over what follows, as DropdownView's menu is: in
        // the row beside the input it squeezed the input to a sliver.
        descendant(".search-bar-dropdown") {
          display(.none)
          position(.absolute)
          top(perc(100))
          insetInlineStart(0)
          insetInlineEnd(0)
          marginBlockStart(spacing4)
          maxHeight(px(300))
          overflowY(.auto)
          backgroundColor(backgroundColorBase)
          border(borderWidthBase, .solid, borderColorSubtle)
          borderRadius(borderRadiusBase)
          zIndex(zIndexDropdown)
        }
        descendant(".search-bar-dropdown[data-open='true']") {
          display(.block)
        }
        descendant(".search-bar-suggestions") {
          listStyle(.none)
          margin(0)
          padding(spacing8, 0)
        }
        // Two rows, as every record is offered: its language › its title,
        // then its class, its voice names and homograph number by the clash rule.
        descendant(".search-bar-suggestion-link") {
          display(.flex)
          flexDirection(.column)
          alignItems(.flexStart)
          gap(spacing4)
          textDecoration(.none)
          color(.inherit)
          width(perc(100))
          padding(spacing8)
          boxSizing(.borderBox)
          transition(.backgroundColor, transitionDurationBase, transitionTimingFunctionSystem)
        }
        // A row is a link, not a dropdown option: no filled highlight.
        // Reached with the arrow keys, it wears LinkView's keyboard focus
        // ring.
        descendant(".search-bar-suggestion-link.active") {
          outline(borderWidthThick, .solid, borderColorBlue)
          outlineOffset(px(-2))
          borderRadius(borderRadiusBase)
        }
        // The name in the link's colors (LinkView's), as the search menu's;
        // its language subtle.
        descendant(".search-bar-suggestion-text") {
          width(perc(100))
          color(colorLink)
          fontSize(fontSizeMedium16)
          fontWeight(fontWeightSemiBold)
          overflowWrap(.breakWord)
        }
        descendant(".search-bar-suggestion-link:hover .search-bar-suggestion-text") { color(colorLinkHover) }
        descendant(".search-bar-suggestion-link:active .search-bar-suggestion-text") { color(colorLinkActive) }
        descendant(".search-bar-suggestion-detail") {
          width(perc(100))
          fontSize(fontSizeMedium16)
          fontWeight(fontWeightNormal)
          color(colorSubtle)
          overflowWrap(.breakWord)
        }
        descendant(".search-bar-suggestion-item") {
          listStyleType(.none)
        }
        descendant(".search-bar-suggestion-item[data-last='false']") {
          borderBlockEnd(borderWidthBase, .solid, borderColorSubtle)
        }
      }
    }

    private func buildClass() -> String {
      var classes = ["search-bar-view"]
      if inSidebar { classes.append("in-sidebar") }
      if openDialog { classes.append("open-dialog") }
      if !`class`.isEmpty { classes.append(`class`) }
      return classes.joined(separator: " ")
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

  public class SearchBarHydration: @unchecked Sendable {
    public static nonisolated(unsafe) var instance: SearchBarHydration?
    private static nonisolated(unsafe) var instances: [SearchBarHydration] = []

    public static func hydrateIfPresent() {
      guard document.querySelector(".search-bar-view") != nil else { return }
      instances.removeAll { !($0.container?.isConnected ?? false) }
      let containers = document.querySelectorAll("[data-search-container=\"true\"]")
      for container in containers {
        if stringEquals(container.getAttribute(data("search-bar-hydrated")) ?? "", "true") { continue }
        // Dialog-trigger bars delegate activation directly to SearchMenuHydration's
        // [data-search-trigger="true"] listener and contain no inline input.
        if container.querySelector("[data-search-input=\"true\"]") == nil { continue }
        // A bar without suggestions is its form's field alone.
        if stringEquals(container.getAttribute(data("suggestions")) ?? "", "false") { continue }
        // Local filter bars (e.g. Sessions list) skip remote typeahead.
        var skipRemote = false
        var ancestor: DOM.Element? = container
        while let node = ancestor {
          if stringEquals(node.getAttribute("data-local-filter") ?? "", "true") {
            skipRemote = true
            break
          }
          ancestor = node.parentElement
        }
        if skipRemote { continue }
        if let hydrated = SearchBarHydration(container: container) {
          container.setAttribute(data("search-bar-hydrated"), "true")
          instances.append(hydrated)
          instance = hydrated
        }
      }
    }

    private var container: DOM.Element?
    private var input: DOM.Element?
    private var button: DOM.Element?
    private var dropdown: DOM.Element?
    private var searchBarSuggestions: DOM.Element?

    private var results: [SearchBarSuggestedLemma] = []
    private var state = SearchBarState()
    private var debounceTimer: Int32?
    private var searchField: String = ""
    private var searchEndpoint: String = ""
    private var resultUrlBase: String = ""

    private enum Constants {
      static let debounceMs = 250.0
    }

    public init?(container: DOM.Element? = nil) {
      self.container = container ?? document.querySelector("[data-search-container=\"true\"]")
      guard let container = self.container else { return nil }

      input = container.querySelector("[data-search-input=\"true\"]")
      guard input != nil else { return nil }

      // Read configuration from data attributes
      searchField = input?.dataset["searchField"] ?? "q"
      searchEndpoint = input?.dataset["searchEndpoint"] ?? "/api/search"
      resultUrlBase = input?.dataset["resultUrlBase"] ?? "/results"

      button = container.querySelector("[data-search-button=\"true\"]")
      guard button != nil else { return nil }

      dropdown = container.querySelector("[data-search-dropdown=\"true\"]")
      guard let dropdown else { return nil }

      searchBarSuggestions = dropdown.querySelector(".search-bar-suggestions")
      guard searchBarSuggestions != nil else { return nil }

      bindEvents()
    }

    private func bindEvents() {
      guard let input, let button else { return }

      // Inline search mode: normal search bar functionality
      _ = input.addEventListener(.input) { [self] (event: Event) in
        self.onInput()
      }

      _ = input.addEventListener(.focus) { [self] (event: Event) in
        self.onFocus()
      }

      _ = input.addEventListener(.keydown) { [self] (event: Event) in
        self.onKeyDown(event: event)
      }

      _ = button.addEventListener(.click) { [self] (event: Event) in
        self.onSearch()
      }

      Self.registerOutsideClick(self)
    }

    private nonisolated(unsafe) static var inlineInstances: [SearchBarHydration] = []
    private nonisolated(unsafe) static var outsideClickBound = false

    private static func registerOutsideClick(_ instance: SearchBarHydration) {
      inlineInstances.removeAll { !($0.container?.isConnected ?? false) }
      inlineInstances.append(instance)
      guard !outsideClickBound else { return }
      outsideClickBound = true
      _ = document.addEventListener(.click) { (event: Event) in
        inlineInstances.removeAll { !($0.container?.isConnected ?? false) }
        guard let target = event.target else { return }
        for bar in inlineInstances where bar.state.isOpen || bar.state.wantOpen || bar.debounceTimer != nil {
          guard let container = bar.container else { continue }
          if !container.contains(target) {
            bar.dismiss()
          }
        }
      }
    }

    private func dismiss() {
      if let timerID = debounceTimer {
        window.clearTimeout(timerID)
        debounceTimer = nil
      }
      _ = state.dismiss()
      render()
    }

    private func onInput() {
      if let timerID = debounceTimer {
        window.clearTimeout(timerID)
        debounceTimer = nil
      }
      let currentValue = (input as? HTML.HTMLInputElement)?.value ?? ""
      let scheduledSequence = state.onInput(currentValue)
      results = []
      render()
      if stringIsEmpty(currentValue) {
        return
      }
      debounceTimer = window.setTimeout(Constants.debounceMs) { [self] in
        self.debounceTimer = nil
        guard self.container?.isConnected == true else { return }
        self.fetchResults(expectedSequence: scheduledSequence)
      }
    }

    private func onFocus() {
      let currentValue = (input as? HTML.HTMLInputElement)?.value ?? ""
      if state.reopenIfMatching(liveQuery: currentValue, resultCount: results.count) {
        render()
      }
    }

    private func onKeyDown(event: Event) {
      if stringEquals(event.key, "Escape") {
        if state.isOpen {
          event.preventDefault()
          event.stopPropagation()
          dismiss()
        } else if state.wantOpen || debounceTimer != nil {
          dismiss()
        }
        return
      }

      guard state.isOpen else { return }

      // Compare keys using event.key
      if stringEquals(event.key, "ArrowDown") {
        let liveQuery = (input as? HTML.HTMLInputElement)?.value ?? ""
        guard !results.isEmpty, state.matchesResults(liveQuery) else { return }
        event.preventDefault()
        state.activeIndex = (state.activeIndex + 1) % results.count
        render()
        return
      }

      if stringEquals(event.key, "ArrowUp") {
        let liveQuery = (input as? HTML.HTMLInputElement)?.value ?? ""
        guard !results.isEmpty, state.matchesResults(liveQuery) else { return }
        event.preventDefault()
        state.activeIndex = (state.activeIndex - 1 + results.count) % results.count
        render()
        return
      }

      if stringEquals(event.key, "Enter") {
        event.preventDefault()
        onSearch()
        return
      }
    }

    private func cStringEquals(
      _ ptr1: UnsafePointer<CChar>, _ ptr2: UnsafePointer<CChar>, _ length: Int
    ) -> Bool {
      for i in 0..<length {
        if ptr1[i] != ptr2[i] { return false }
      }
      return ptr1[length] == 0
    }

    private func onSearch() {
      let q = (input as? HTML.HTMLInputElement)?.value ?? ""
      if state.activeIndex >= 0 && state.activeIndex < results.count && state.matchesResults(q) {
        let target = href(of: results[state.activeIndex])
        if LinkView.isSafeURL(target) {
          location.href = target
        }
        return
      }
      let target = stringIsEmpty(q)
        ? resultUrlBase
        : stringJoin([resultUrlBase, "?", searchField, "=", encodeURIComponent(q)], separator: "")
      if LinkView.isSafeURL(target) {
        location.href = target
      }
    }

    private func fetchResults(expectedSequence: Int) {
      guard let input, container?.isConnected == true else { return }
      let query = (input as? HTML.HTMLInputElement)?.value ?? ""
      guard let asked = state.beginFetch(liveQuery: query, expectedSequence: expectedSequence) else {
        if stringIsEmpty(query) {
          results = []
          render()
        }
        return
      }

      let url = stringJoin([searchEndpoint, "?", searchField, "=", encodeURIComponent(query)], separator: "")

      input.fetch(url) { [self] (jsonString: String?) in
        let isConnected = self.container?.isConnected == true
        let liveQuery = (self.input as? HTML.HTMLInputElement)?.value ?? ""
        guard isConnected, asked == self.state.sequence, self.state.wantOpen, stringEquals(liveQuery, query) else {
          return
        }
        guard let json = jsonString else {
          console.error("SearchBar fetch failed")
          if self.state.failResponse(sequence: asked, isConnected: isConnected) {
            self.results = []
            self.render()
          }
          return
        }

        // Parse JSONFormattable response manually
        if let parsed = self.parseSearchResponse(json) {
          guard self.state.acceptResponse(
            query: query,
            sequence: asked,
            liveQuery: liveQuery,
            isConnected: isConnected,
            resultCount: parsed.count
          ) else { return }
          self.results = parsed
          self.render()
        } else {
          console.error("SearchBar: Failed to parse JSONFormattable")
          if self.state.failResponse(sequence: asked, isConnected: isConnected) {
            self.results = []
            self.render()
          }
        }
      }
    }

    private func render() {
      guard let dropdown else { return }
      guard let searchBarSuggestions = searchBarSuggestions else { return }

      dropdown.setAttribute(data("open"), state.isOpen)
      searchBarSuggestions.innerHTML = ""

      // Each row's detail by the clash rule (`RecordLabelView.metas`).
      let metas = RecordLabelView.metas(
        results.map {
          RecordLabelView.Entry(
            language: $0.language, title: $0.text, type: $0.type, voiceNames: $0.voiceNames, homograph: $0.homograph)
        })
      for (index, result) in results.enumerated() {
        // Its language › its title, as a breadcrumb, as
        // SearchMenuView and DropdownView's record options draw it.
        let textSpan = document.createElement(.span)
        textSpan.className = "search-bar-suggestion-text"
        textSpan.innerHTML = BreadcrumbLabelView(
          context: stringIsEmpty(result.language) ? "—" : result.language, text: result.text
        ).render()

        // Its class, and its voice names and homograph number only where they
        // tell it from another row.
        let detailSpan = document.createElement(.span)
        detailSpan.className = "search-bar-suggestion-detail"
        detailSpan.textContent = stringJoin(metas[index], separator: " › ")

        // Create link with flex layout
        let a = document.createElement(.a)
        a.className = "search-bar-suggestion-link"

        if index == state.activeIndex {
          _ = a.classList.add("active")
        }

        let target = href(of: result)
        if LinkView.isSafeURL(target) {
          a.href = target
        }

        a.appendChild(textSpan)
        a.appendChild(detailSpan)

        // Create list item
        let li = document.createElement(.li)
        li.className = "search-bar-suggestion-item"
        li.setAttribute(data("last"), index == results.count - 1)

        li.appendChild(a)

        searchBarSuggestions.appendChild(li)
      }
    }

  }

  extension SearchBarHydration {
    /// Where a suggestion leads: the record's own path, as the answer gives
    /// it (JSON writes its slashes "\/"). Every result carries one
    /// (`SearchResultDTO.url`).
    fileprivate func href(of result: SearchBarSuggestedLemma) -> String {
      stringReplace(result.url, "\\/", "/")
    }
  }

  struct SearchBarSuggestedLemma {
    let id: Int
    let text: String
    let language: String
    /// Its voice names as text (`voiceNames`): a biblio-record's own, a
    /// lexico-record's those of the work holding its earliest attestation; "—" for none.
    let voiceNames: String
    /// Its type (Book, Noun…); "" when it has none.
    let type: String
    let homograph: Int
    let url: String
  }

  extension SearchBarHydration {
    // Simple JSONFormattable parser for search API response
    // Expected format: {"exact": [...], "partial": [...]}
    private func parseSearchResponse(_ json: String) -> [SearchBarSuggestedLemma]? {
      var results: [SearchBarSuggestedLemma] = []

      let exactStrs = searchResultArray(in: json, key: "exact")
      let partialStrs = searchResultArray(in: json, key: "partial")

      for str in exactStrs + partialStrs {
        let text = searchResultValue(in: str, key: "text")
        let language = searchResultValue(in: str, key: "language")
        // Its homograph number where its address is numbered; 0 for none.
        let homographStr = searchResultValue(in: str, key: "homograph")
        let homograph = parseInt(homographStr) ?? 0
        let idStr = searchResultValue(in: str, key: "id")
        // Handle string ID to Int conversion safely, or default to 0 if alphanumeric
        let id = parseInt(idStr) ?? 0

        if !stringIsEmpty(text) {
          results.append(
            SearchBarSuggestedLemma(
              id: id,
              text: text,
              language: language,
              voiceNames: searchResultValue(in: str, key: "voiceNames"),
              type: searchResultValue(in: str, key: "class"),
              homograph: homograph,
              url: searchResultValue(in: str, key: "url")
            ))
        }
      }

      return results
    }
  }
#endif
