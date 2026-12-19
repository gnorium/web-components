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
        // Input - if openDialog is true, make it read-only and use it as a trigger
        input()
          .type(.search)
          .name(searchField)
          .value(value)
          .class("search-bar-input")
          .placeholder(placeholder)
          .ariaLabel(ariaLabel)
          .autocomplete(.off)
          .data("search-input", true)
          .data("search-trigger", openDialog ? "true" : "false")
          .data("search-field", searchField)
          .data("search-endpoint", searchEndpoint)
          .data("result-url-base", resultUrlBase)
          .readonly(openDialog)
          // A long query fades at rest (`edgeFadeView(control:input:)`).
          .data("edge-fade-view", true)
          .style {
            selector("&") {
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
            }

            // The trigger bar (HomeView's) opens the search dialog: a pointer.
            selector("&[data-search-trigger='true']") {
              cursor(.pointer)
            }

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

        // Button
        button {
          SearchIconView(size: lineHeightSmall22)
        }
        .type(suggestions ? .button : .submit)
        .class("search-bar-button")
        .ariaLabel("Search")
        .data("search-button", true)
        .style {
          selector("&") {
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
          }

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

          media(maxWidth(maxWidthBreakpointPhoneNarrow)) {
            paddingInlineStart(rem(0.5))
          }
        }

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
            .style {
              selector("&") {
                listStyle(.none)
                margin(0)
                padding(spacing8, 0)
              }
            }
          }
          .class("search-bar-dropdown")
          .data("search-dropdown", true)
          .data("open", false)
        }
      }
      .class(buildClass())
      .data("search-container", true)
      .data("suggestions", suggestions)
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
        // Two rows, as every record is offered: its language › its title,
        // then its class, its voice names and homograph number by the clash rule.
        descendant(".search-bar-suggestion-link") {
          display(.flex)
          flexDirection(.column)
          alignItems(.flexStart)
          gap(spacing2)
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

    private var query = ""
    private var results: [SearchBarSuggestedLemma] = []
    private var isOpen = false
    private var activeIndex = -1
    private var debounceTimer: Int32?
    private var fetchSequence = 0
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

      // Check if this is a search trigger (opens dialog) or regular search bar (inline search)
      let isTrigger = stringEquals(input.dataset.searchTrigger.value ?? "", "true")

      if isTrigger {
        // openDialog mode: clicking opens the search dialog
        _ = input.addEventListener(.click) { [self] (event: Event) in
          self.openSearchDialog()
        }

        _ = button.addEventListener(.click) { [self] (event: Event) in
          self.openSearchDialog()
        }
      } else {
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
        for bar in inlineInstances where bar.isOpen {
          guard let container = bar.container else { continue }
          if !container.contains(target) {
            bar.isOpen = false
            bar.render()
          }
        }
      }
    }

    private func openSearchDialog() {
      // Open the search dialog by dispatching a custom event
      let event = document.createCustomEvent("open-search-dialog", detail: "{}")
      document.dispatchEvent(event)
    }

    private var resultsQuery: String = ""

    private func onInput() {
      if let timerID = debounceTimer {
        window.clearTimeout(timerID)
        debounceTimer = nil
      }
      activeIndex = -1
      let currentValue = (input as? HTML.HTMLInputElement)?.value ?? ""
      if stringIsEmpty(currentValue) {
        fetchSequence += 1
        results = []
        resultsQuery = ""
        isOpen = false
        render()
        return
      }
      debounceTimer = window.setTimeout(Constants.debounceMs) { [self] in
        self.debounceTimer = nil
        self.fetchResults()
      }
    }

    private func onFocus() {
      if !results.isEmpty {
        isOpen = true
        render()
      }
    }

    private func onKeyDown(event: Event) {
      guard isOpen else { return }

      // Compare keys using event.key
      if stringEquals(event.key, "ArrowDown") {
        guard !results.isEmpty else { return }
        event.preventDefault()
        activeIndex = (activeIndex + 1) % results.count
        render()
        return
      }

      if stringEquals(event.key, "ArrowUp") {
        guard !results.isEmpty else { return }
        event.preventDefault()
        activeIndex = (activeIndex - 1 + results.count) % results.count
        render()
        return
      }

      if stringEquals(event.key, "Enter") {
        event.preventDefault()
        onSearch()
        return
      }

      if stringEquals(event.key, "Escape") {
        event.preventDefault()
        isOpen = false
        render()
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
      if activeIndex >= 0 && activeIndex < results.count && stringEquals(resultsQuery, q) {
        let target = href(of: results[activeIndex])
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

    private func fetchResults() {
      guard let input else { return }
      fetchSequence += 1
      let asked = fetchSequence
      let query = (input as? HTML.HTMLInputElement)?.value ?? ""
      guard !stringIsEmpty(query) else {
        results = []
        isOpen = false
        activeIndex = -1
        render()
        return
      }
      self.query = query

      let url = stringJoin([searchEndpoint, "?", searchField, "=", encodeURIComponent(query)], separator: "")

      input.fetch(url) { [self] (jsonString: String?) in
        guard asked == self.fetchSequence else { return }
        guard let json = jsonString else {
          console.error("SearchBar fetch failed")
          self.results = []
          self.isOpen = false
          self.activeIndex = -1
          self.render()
          return
        }

        // Parse JSONFormattable response manually
        if let parsed = self.parseSearchResponse(json) {
          if parsed.isEmpty { console.log("SearchBar 0 results for \(query)") }
          self.results = parsed
          self.resultsQuery = query
          self.isOpen = !parsed.isEmpty
          self.activeIndex = -1
          // Drawn now: the answer was only kept, and shown at the next key
          // press or focus.
          self.render()
        } else {
          console.error("SearchBar: Failed to parse JSONFormattable")
          self.results = []
          self.resultsQuery = ""
          self.isOpen = false
          self.activeIndex = -1
          self.render()
        }
      }
    }

    private func render() {
      guard let dropdown else { return }
      guard let searchBarSuggestions = searchBarSuggestions else { return }

      dropdown.setAttribute(data("open"), isOpen)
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

        if index == activeIndex {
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
