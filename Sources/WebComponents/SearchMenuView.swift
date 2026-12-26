import EmbeddedSwiftUtilities

/// Query ownership and URL transport helpers for SearchMenuView.
/// Live-query ownership compares the exact unstripped user query so literally
/// quoted queries (e.g. `"hamlet"`) are never self-rejected; normalization and
/// percent-encoding happen strictly for URL transport.
struct SearchMenuQuery {
  static func matchesLive(originatingQuery: String, liveQuery: String) -> Bool {
    stringEquals(originatingQuery, liveQuery)
  }

  static func encodeForTransport(_ string: String) -> String {
    var bytes: [UInt8] = []
    for byte in Array(string.utf8) {
      // RFC 3986 unreserved characters: A-Z, a-z, 0-9, -, _, ., ~
      if (byte >= 65 && byte <= 90)
        || (byte >= 97 && byte <= 122)
        || (byte >= 48 && byte <= 57)
        || byte == 45 || byte == 95 || byte == 46 || byte == 126
      {
        bytes.append(byte)
      } else {
        bytes.append(37)  // '%'
        let upper = (byte >> 4) & 0xF
        let lower = byte & 0xF
        func hexChar(_ v: UInt8) -> UInt8 { v < 10 ? 48 + v : 65 + (v - 10) }
        bytes.append(hexChar(upper))
        bytes.append(hexChar(lower))
      }
    }
    return String(decoding: bytes, as: UTF8.self)
  }
}

struct SearchMenuResponseItem: Sendable, Equatable {
  let id: Int
  let text: String
  let subtext: String
  /// Its voice names as text (`voiceNames`): a biblio-record's own, a
  /// lexico-record's those of the work holding its earliest attestation; "—" for none.
  let voiceNames: String
  /// Its type (Book, Noun…); "" when it has none.
  let type: String
  /// The record's own path, as the answer gives it: every result
  /// carries one (`SearchResultDTO.url`).
  let url: String
  let homograph: Int
  let color: String

  static func == (lhs: SearchMenuResponseItem, rhs: SearchMenuResponseItem) -> Bool {
    lhs.id == rhs.id
      && stringEquals(lhs.text, rhs.text)
      && stringEquals(lhs.subtext, rhs.subtext)
      && stringEquals(lhs.voiceNames, rhs.voiceNames)
      && stringEquals(lhs.type, rhs.type)
      && stringEquals(lhs.url, rhs.url)
      && lhs.homograph == rhs.homograph
      && stringEquals(lhs.color, rhs.color)
  }
}

/// Strict RFC 8259 search response parser distinguishing malformed or error
/// payloads (`nil`) from valid empty result sets (`[]`).
enum SearchMenuResponse {
  static func parse(
    _ json: String,
    textKey: String = "title",
    subtextKey: String = "subtitle",
    voiceNamesKey: String = "voiceNames",
    homographKey: String = "homograph",
    colorKey: String = "color"
  ) -> [SearchMenuResponseItem]? {
    let trimmed = stringTrim(json)
    guard !stringIsEmpty(trimmed) else { return nil }

    let allStrs: [String]
    if stringStartsWith(trimmed, "{") {
      guard case .success(let members) = parseJSONObjectMembers(trimmed) else {
        return nil
      }
      var exactStrs: [String] = []
      var partialStrs: [String] = []
      var foundResultArray = false
      for (memberKey, rawValue) in members {
        if stringEquals(memberKey, "exact") {
          guard case .success(let elements) = parseJSONArrayElements(rawValue) else {
            return nil
          }
          exactStrs = elements
          foundResultArray = true
        } else if stringEquals(memberKey, "partial") {
          guard case .success(let elements) = parseJSONArrayElements(rawValue) else {
            return nil
          }
          partialStrs = elements
          foundResultArray = true
        }
      }
      guard foundResultArray else { return nil }
      allStrs = exactStrs + partialStrs
    } else if stringStartsWith(trimmed, "[") {
      guard case .success(let elements) = parseJSONArrayElements(trimmed) else {
        return nil
      }
      allStrs = elements
    } else {
      return nil
    }

    var results: [SearchMenuResponseItem] = []
    for str in allStrs {
      let fields = jsonTopLevelFields(str)
      var textValue = ""
      var subtextValue = ""
      var voiceNamesValue = ""
      var homographStr = ""
      var idStr = ""
      var colorValue = ""
      var typeValue = ""
      var urlValue = ""
      for (key, value) in fields {
        if stringEquals(key, textKey) { textValue = value }
        if stringEquals(key, subtextKey) { subtextValue = value }
        if stringEquals(key, voiceNamesKey) { voiceNamesValue = value }
        if stringEquals(key, homographKey) { homographStr = value }
        if stringEquals(key, "id") { idStr = value }
        if stringEquals(key, colorKey) { colorValue = value }
        if stringEquals(key, "class") { typeValue = value }
        if stringEquals(key, "url") { urlValue = value }
      }
      if !stringIsEmpty(textValue) {
        results.append(
          SearchMenuResponseItem(
            id: parseInt(idStr) ?? 0,
            text: textValue,
            subtext: subtextValue,
            voiceNames: voiceNamesValue,
            type: typeValue,
            url: urlValue,
            homograph: parseInt(homographStr) ?? 0,
            color: stringIsEmpty(colorValue) ? "blue" : colorValue
          ))
      }
    }
    return results
  }
}

#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  public struct SearchMenuView: HTMLContent {
    let id: String
    let placeholder: String
    let results: [SearchResult]?
    let `class`: String
    let searchField: String
    let searchEndpoint: String
    let resultUrlBase: String
    let resultTextKey: String
    let resultSubtextKey: String
    let resultVoiceNamesKey: String
    let resultHomographKey: String
    let resultColorKey: String
    let tabs: [SearchMenuTab]
    let localStorageKey: String

    public struct SearchMenuTab: Sendable {
      let name: String
      let label: String
      let searchEndpoint: String
      let searchField: String
      let resultUrlBase: String
      let resultTextKey: String
      let resultSubtextKey: String
      let resultVoiceNamesKey: String
      let resultHomographKey: String
      let resultColorKey: String

      public init(
        name: String, label: String,
        searchEndpoint: String, searchField: String,
        resultUrlBase: String,
        resultTextKey: String, resultSubtextKey: String,
        resultVoiceNamesKey: String = "voiceNames",
        resultHomographKey: String = "homograph",
        resultColorKey: String = "color"
      ) {
        self.name = name
        self.label = label
        self.searchEndpoint = searchEndpoint
        self.searchField = searchField
        self.resultUrlBase = resultUrlBase
        self.resultTextKey = resultTextKey
        self.resultSubtextKey = resultSubtextKey
        self.resultVoiceNamesKey = resultVoiceNamesKey
        self.resultHomographKey = resultHomographKey
        self.resultColorKey = resultColorKey
      }
    }

    public struct SearchResult: Sendable {
      let id: String
      let term: String
      let matchedSegments: [MatchedSegment]
      let metadata: String?

      public struct MatchedSegment: Sendable {
        let text: String
        let isMatch: Bool

        public init(text: String, isMatch: Bool) {
          self.text = text
          self.isMatch = isMatch
        }
      }

      public init(
        id: String, term: String, matchedSegments: [MatchedSegment], metadata: String? = nil
      ) {
        self.id = id
        self.term = term
        self.matchedSegments = matchedSegments
        self.metadata = metadata
      }
    }

    public init(
      id: String = "search-menu",
      placeholder: String = "Search title",
      results: [SearchResult]? = nil,
      class: String = "",
      searchField: String = "q",
      searchEndpoint: String = "/api/search",
      resultUrlBase: String = "/results",
      resultTextKey: String = "title",
      resultSubtextKey: String = "subtitle",
      resultVoiceNamesKey: String = "voiceNames",
      resultHomographKey: String = "homograph",
      resultColorKey: String = "color",
      tabs: [SearchMenuTab] = [],
      localStorageKey: String = "search-tab"
    ) {
      self.id = id
      self.placeholder = placeholder
      self.results = results
      self.`class` = `class`
      self.searchField = searchField
      self.searchEndpoint = searchEndpoint
      self.resultUrlBase = resultUrlBase
      self.resultTextKey = resultTextKey
      self.resultSubtextKey = resultSubtextKey
      self.resultVoiceNamesKey = resultVoiceNamesKey
      self.resultHomographKey = resultHomographKey
      self.resultColorKey = resultColorKey
      self.tabs = tabs
      self.localStorageKey = localStorageKey
    }

    private func tabConfigsJSON() -> String {
      var entries: [String] = []
      for tab in tabs {
        let esc = { (s: String) -> String in
          s.replacingOccurrences(of: "\\", with: "\\\\")
           .replacingOccurrences(of: "\"", with: "\\\"")
        }
        entries.append(
          "\"\(esc(tab.name))\":{"
          + "\"searchEndpoint\":\"\(esc(tab.searchEndpoint))\""
          + ",\"searchField\":\"\(esc(tab.searchField))\""
          + ",\"resultUrlBase\":\"\(esc(tab.resultUrlBase))\""
          + ",\"resultTextKey\":\"\(esc(tab.resultTextKey))\""
          + ",\"resultSubtextKey\":\"\(esc(tab.resultSubtextKey))\""
          + ",\"resultVoiceNamesKey\":\"\(esc(tab.resultVoiceNamesKey))\""
          + ",\"resultHomographKey\":\"\(esc(tab.resultHomographKey))\""
          + ",\"resultColorKey\":\"\(esc(tab.resultColorKey))\""          + "}"
        )
      }
      return "{\(entries.joined(separator: ","))}"
    }

    public func build() -> DOM.Node {
      // Its results are drawn on the client, each named by a
      // BreadcrumbLabelView: built here so the page links its style sheet.
      _ = RecordLabelView(context: "—", text: "", meta: "").build()
      let searchPanelID = "\(id)-panel"
      let initialActiveTab = tabs.first?.name ?? ""
      var inputRow = div {
        // Search input at top
        TypeaheadSearchView(
          id: id,
          formAction: resultUrlBase,
          highlightQuery: true,
          showThumbnail: false,
          autoExpandWidth: false,
          showEmptyQueryResults: false,
          placeholder: placeholder,
          searchIcon: true,
          class: "search-menu-typeahead"
        )
        CloseButtonView(
          ariaLabel: "Close search",
          size: .large,
          class: "search-menu-close"
        )
      }
      .class("search-menu-input-row")
      if !tabs.isEmpty {
        inputRow = inputRow
          .id(searchPanelID)
          .role("tabpanel")
          .ariaLabelledby("search-menu-tab-\(initialActiveTab)")
      }
      // Full-screen search menu - iOS-style
      return div {
        // Backdrop with blur effect
        div {}
          .class("search-menu-backdrop")
          .data("search-menu-backdrop", "true")
          .ariaHidden(true)

        // Search menu container - full screen
        div {
          ContainerView(size: .full) {
        div {
          // Search category tabs
          if !tabs.isEmpty {
            TabsView(
              tabs: tabs.map { TabView(name: $0.name, label: $0.label) {} },
              activeTab: initialActiveTab,
              variant: .solid,
              class: "search-menu-tabs",
              fullWidth: true,
              localStorageKey: localStorageKey,
              idPrefix: "search-menu-",
              controlsID: searchPanelID
            )
          }
            inputRow

              // Footer with keyboard hints
              div {
                div {
                  // Navigation
                  div {
                    kbd { "↑" }
                      .class("keyboard-hint-key")
                    kbd { "↓" }
                      .class("keyboard-hint-key")
                    span { "to navigate" }
                      .class("keyboard-hint-label")
                  }
                  .class("keyboard-hint-group")

                  // Selection
                  div {
                    kbd { "↵" }
                      .class("keyboard-hint-key")
                    span { "to select" }
                      .class("keyboard-hint-label")
                  }
                  .class("keyboard-hint-group")

                  // Close
                  div {
                    kbd { "esc" }
                      .class("keyboard-hint-key")
                    span { "to close" }
                      .class("keyboard-hint-label")
                  }
                  .class("keyboard-hint-group")
                }
                .class("keyboard-hint-container")

                ButtonView(
                  label: KeyboardShortcuts.SearchShortcutMode.slash.buttonText,
                  buttonColor: .gray,
                  weight: .subtle,
                  size: .medium,
                  ariaLabel: KeyboardShortcuts.SearchShortcutMode.slash.ariaLabel,
                  class: "search-menu-shortcut-toggle",
                  data: [("shortcut-mode", KeyboardShortcuts.SearchShortcutMode.slash.storageValue)]
                )
              }
              .class("search-menu-footer")
            }
            .class("search-menu-content")
          }
        }
        .class("search-menu-container")
        .data("search-menu-container", "true")
        .data("search-field", searchField)
        .data("search-endpoint", searchEndpoint)
        .data("result-url-base", resultUrlBase)
        .data("result-text-key", resultTextKey)
        .data("result-subtext-key", resultSubtextKey)
        .data("result-voice-names-key", resultVoiceNamesKey)
        .data("result-homograph-key", resultHomographKey)
        .data("result-color-key", resultColorKey)
        .data("local-storage-key", localStorageKey)
        .data("has-tabs", tabs.isEmpty ? "false" : "true")
        .data("tab-configs", tabConfigsJSON())
      }
      .class(`class`.isEmpty ? "search-menu-view" : "search-menu-view \(`class`)")
      .role("dialog")
      .ariaModal(true)
      .ariaLabel("Search")
      .ariaHidden(true)
      .setAttribute("inert", "")
      .data("search-menu", "true")
      .data("state", "closed")
      .style {
        selector("&") {
          display(.none)
          position(.fixed)
          top(px(96))
          insetInlineStart(0)
          width(perc(100))
          height(calc(dvh(100) - px(96)))
          overflow(.hidden)
          zIndex(zIndexOverlay)
          pointerEvents(.none)
        }
        descendant(".search-menu-backdrop") {
          position(.absolute)
          top(0)
          insetInlineStart(0)
          width(perc(100))
          height(perc(100))
          backgroundColor(backgroundColorBackdropDark)
          backdropFilter(blur(rem(1)))
          webkitBackdropFilter(blur(rem(1)))
          opacity(0)
          transition(.opacity, transitionDurationMedium, transitionTimingFunctionSystem)
          zIndex(0)
        }
        descendant(".search-menu-container") {
          position(.relative)
          width(perc(100))
          maxHeight(perc(100))
          backgroundColor(backgroundColorBase)
          paddingBlock(spacing8)
          borderBlockEnd(borderWidthBase, .solid, borderColorSubtle)
          boxSizing(.borderBox)
          overflowY(.auto)
          opacity(0)
          transform(translateY(perc(-100)))
          zIndex(1)
          transition(
            (.opacity, transitionDurationMedium, transitionTimingFunctionSystem),
            (.transform, transitionDurationMedium, transitionTimingFunctionSystem)
          )
        }
        descendant(".search-menu-input-row") {
          display(.flex)
          flexDirection(.row)
          alignItems(.flexStart)
          gap(spacing8)
        }
        descendant(".search-menu-typeahead") {
          flex(1)
          minWidth(0)
          width(perc(100))
        }
        descendant(".search-menu-close") {
          flexShrink(0)
        }
        descendant(".search-menu-content") {
          display(.flex)
          flexDirection(.column)
          gap(spacing8)
        }
        descendant(".search-menu-footer") {
          display(.none)
          alignItems(.center)
          justifyContent(.spaceBetween)
          flexWrap(.wrap)
          gap(spacing12)
          padding(0)
        }
        descendant(".keyboard-hint-container") {
          display(.flex)
          gap(spacing16)
          alignItems(.center)
          flexWrap(.wrap)
        }
        descendant(".keyboard-hint-group") {
          display(.flex)
          alignItems(.center)
          gap(spacing8)
        }
        descendant(".keyboard-hint-key") {
          display(.inlineFlex)
          alignItems(.center)
          justifyContent(.center)
          // A key cap, 4 on every side of its 16px type's 22px line and its
          // border: 32.
          minWidth(calc(spacing4 * 2 + lineHeightSmall22 + borderWidthBase * 2))
          height(calc(spacing4 * 2 + lineHeightSmall22 + borderWidthBase * 2))
          padding(spacing4)
          boxSizing(.borderBox)
          fontFamily(typographyFontMono)
          fontSize(fontSizeMedium16)
          fontWeight(fontWeightSemiBold)
          color(colorBase)
          backgroundColor(backgroundColorNeutralSubtle)
          border(borderWidthBase, .solid, borderColorSubtle)
          borderRadius(borderRadiusMinimal)
          lineHeight(lineHeightSmall22)
        }
        descendant(".keyboard-hint-label") {
          fontFamily(typographyFontSans)
          fontSize(fontSizeMedium16)
          color(colorSubtle)
        }
        selector("&[data-state='opening']", "&[data-state='open']", "&[data-state='closing']") {
          display(.flex)
          // The panel is as tall as what it holds; the rest of the overlay is
          // backdrop. Flex stretches its children by default, so the panel grew
          // to the full height of the viewport and painted white over the blur—the
          // search menu appeared to have no backdrop at all.
          alignItems(.flexStart)
        }
        selector("&[data-state='opening']", "&[data-state='open']") { pointerEvents(.auto) }
        // Both visible layers must receive events: the backdrop closes the menu
        // and the panel accepts focus and typing. The base state stays inert.
        selector(
          "&[data-state='opening'] [data-search-menu-backdrop='true']",
          "&[data-state='open'] [data-search-menu-backdrop='true']"
        ) { pointerEvents(.auto) }
        descendant("[data-search-menu-container='true']") { pointerEvents(.none) }
        selector(
          "&[data-state='opening'] [data-search-menu-container='true']",
          "&[data-state='open'] [data-search-menu-container='true']"
        ) { pointerEvents(.auto) }
        descendant("[data-search-menu-container='true']") { transform(translateY(perc(-100))) }
        descendant(".search-menu-retry") {
          display(.inlineFlex)
          alignItems(.center)
          justifyContent(.center)
          padding(spacing8)
          boxSizing(.borderBox)
          fontFamily(typographyFontSans)
          fontSize(fontSizeMedium16)
          fontWeight(fontWeightSemiBold)
          lineHeight(lineHeightSmall22)
          color(colorBlue)
          backgroundColor(backgroundColorTransparent)
          border(borderWidthBase, .solid, borderColorBlue)
          borderRadius(borderRadiusPill)
          cursor(cursorBaseHover)
          whiteSpace(.nowrap)
          transition(transitionPropertyBase, transitionDurationBase, transitionTimingFunctionSystem)
          pseudoClass(.hover) {
            backgroundColor(backgroundColorBlueSubtle)
          }
          pseudoClass(.active) {
            backgroundColor(backgroundColorBlueActive)
            color(colorInverted)
            borderColor(borderColorBlueActive)
          }
          pseudoClass(.focusVisible) {
            outline(borderWidthThick, .solid, borderColorBlueFocus)
            outlineOffset(borderWidthBase)
          }
        }
        descendant(".search-menu-results") {
          flexDirection(.column)
          gap(spacing8)
          maxHeight(calc(dvh(100) - px(256)))
          overflowY(.auto)
        }
        descendant(".search-menu-results[data-open='true']") { display(.flex) }
        descendant(".search-menu-results[data-open='false']") { display(.none) }
        // A row never shrinks below its two lines: the results are a
        // scrolling column, whose rows would otherwise be squeezed to fit
        // its height, their meta line spilling onto the next row.
        descendant(".search-menu-result") {
          flexShrink(0)
          display(.flex)
          alignItems(.center)
          gap(spacing12)
          padding(spacing8)
          minHeight(spacing64)
          fontFamily(typographyFontSans)
          fontSize(fontSizeMedium16)
          lineHeight(lineHeightSmall22)
          color(colorBase)
          backgroundColor(backgroundColorTransparent)
          border(borderWidthBase, .solid, borderColorSubtle)
          borderRadius(borderRadiusBase)
          cursor(cursorBase)
          userSelect(.none)
          textDecoration(textDecorationNone)
          boxSizing(.borderBox)
          transition(transitionPropertyBase, transitionDurationBase, transitionTimingFunctionUser)
          pseudoClass(.hover) { cursor(cursorBaseHover) }
        }
        // A row is a link, not a dropdown option: no filled highlight.
        // Reached with the arrow keys (aria-selected) or under the pointer,
        // it wears a field's ring: its own border blue and a ring of the
        // same color, two pixels of blue in all. The ring runs just inside
        // the border, not outside it: the results scroll, and their edge
        // would clip it. Important: the typeahead's own aria-selected rule
        // draws a light blue fill and a thin ring.
        selector("& .search-menu-result[aria-selected='true']", "& .search-menu-result:hover") {
          backgroundColor(backgroundColorTransparent).important()
          borderColor(borderColorBlue).important()
          outline(borderWidthBase, .solid, borderColorBlue).important()
          outlineOffset(px(-2)).important()
        }
        descendant(".search-menu-result-text") {
          display(.flex)
          flexDirection(.column)
          minWidth(px(0))
          flex(1)
        }
        descendant(".search-menu-biblio-result") {
          alignItems(.stretch)
          minHeight(0)
        }
        // Its two rows are a RecordLabelView's; the meta row keeps its
        // subtle color whatever the typeahead's active row sets.
        descendant(".search-menu-result .record-label-meta") {
          color(colorSubtle).important()
        }
        // The title in the link's colors (LinkView's): its color, its hover
        // color under the pointer, its active color pressed.
        descendant(".search-menu-result[data-color='blue'] .record-label-title") { color(colorLink) }
        descendant(".search-menu-result[data-color='green'] .record-label-title") { color(colorGreen) }
        descendant(".search-menu-result[data-color='red'] .record-label-title") { color(colorRed) }
        descendant(".search-menu-result[data-color='blue']:hover .record-label-title") {
          color(colorLinkHover)
        }
        descendant(".search-menu-result[data-color='blue']:active .record-label-title") {
          color(colorLinkActive)
        }
        // Outranks the typeahead's aria-selected label blue.
        descendant(".search-menu-result[data-color='blue'][aria-selected='true'] .record-label-title") {
          color(colorLink)
        }
        descendant(".search-menu-result[data-color='blue'][aria-selected='true']:hover .record-label-title") {
          color(colorLinkHover)
        }
        selector("&[data-state='open'] [data-search-menu-backdrop='true']") {
          opacity(1)
          pointerEvents(.auto)
        }
        selector("&[data-state='open'] [data-search-menu-container='true']") {
          opacity(1)
          transform(translateY(px(0)))
          // The closed panel must not intercept the backdrop, but the open
          // panel must receive input. Without this, clicks pass through the
          // search field to the backdrop and immediately close the menu.
          pointerEvents(.auto)
        }
        selector("&[data-state='open'] .search-menu-footer") { display(.flex) }
      }
      .style(prefix: false) {
        selector("body[data-search-menu-open='true']") { overflow(.hidden) }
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

  /// The objects of a search answer's JSON array, each as its own text, by
  /// brace depth (ignoring braces inside JSON strings): SearchMenuView's and
  /// SearchBarView's results alike.
  func searchResultObjects(in arrayContent: String) -> [String] {
    var objects: [String] = []
    var braceDepth = 0
    var objStart = 0
    var inString = false
    var escaped = false

    let bytes = Array(arrayContent.utf8)
    var i = 0
    while i < bytes.count {
      let char = bytes[i]
      if inString {
        if escaped {
          escaped = false
        } else if char == 92 {  // '\\'
          escaped = true
        } else if char == 34 {  // '"'
          inString = false
        }
      } else if char == 34 {  // '"'
        inString = true
      } else if char == 123 {  // '{'
        if braceDepth == 0 {
          objStart = i
        }
        braceDepth += 1
      } else if char == 125 {  // '}'
        braceDepth -= 1
        if braceDepth == 0 {
          objects.append(String(decoding: Array(bytes[objStart...i]), as: UTF8.self))
        }
      }
      i += 1
    }
    return objects
  }

  /// Extracts a JSON array of objects under top-level `key` from a JSON response
  /// object using structural parsing (`jsonObjectMembers` + `jsonArrayElements`),
  /// so matching substrings inside other string values can never spoof results.
  func searchResultArray(in source: String, key: String) -> [String] {
    for (memberKey, rawValue) in jsonObjectMembers(source) where stringEquals(memberKey, key) {
      let trimmed = stringTrim(rawValue)
      guard stringStartsWith(trimmed, "[") else { return [] }
      return jsonArrayElements(trimmed)
    }
    return []
  }

  /// Extracts a top-level string/number/bool value for `key` from a single
  /// search result JSON object, properly decoding escapes including `\uXXXX`.
  func searchResultValue(in obj: String, key: String) -> String {
    for (memberKey, value) in jsonTopLevelFields(obj) {
      if stringEquals(memberKey, key) {
        return value
      }
    }
    return ""
  }

  /// Unwraps a JSON-stringified CustomEvent detail string, decoding `\uXXXX`,
  /// `\"`, `\\`, etc. so queries containing quotes or backslashes are preserved.
  private func decodeSearchDetail(_ raw: String) -> String {
    if let decoded = jsonStringLiteral(raw) { return decoded }
    return raw
  }

  public class SearchMenuHydration: @unchecked Sendable {
    public static nonisolated(unsafe) var instance: SearchMenuHydration?

    public static func hydrateIfPresent() {
      guard instance == nil, document.querySelector(".search-menu-view") != nil else { return }
      let h = SearchMenuHydration()
      h.hydrate()
      instance = h
    }

    private var searchField: String = ""
    private var searchEndpoint: String = ""
    private var resultUrlBase: String = ""
    private var resultTextKey: String = "title"
    private var resultSubtextKey: String = "subtitle"
    private var resultVoiceNamesKey: String = "voiceNames"
    private var resultHomographKey: String = "homograph"
    private var resultColorKey: String = "color"
    private var localStorageKey: String = "search-tab"
    private var currentTabName: String = ""
    private var isMenuOpen: Bool = false
    private var lastInvoker: DOM.Element? = nil
    private var searchSequence: Int = 0
    private var menuTransitionGeneration: Int = 0
    private var shortcutMode: KeyboardShortcuts.SearchShortcutMode = .slash
    private var shortcutModeInMemoryOnly: Bool = false
    private var savedScrollX: Double = 0
    private var savedScrollY: Double = 0
    private var hasSavedScroll: Bool = false

    public init() {}

    private func syncShortcutButton() {
      guard let toggle = document.querySelector("[data-search-menu=\"true\"] .search-menu-shortcut-toggle")
      else { return }
      if let labelEl = toggle.querySelector(".button-label") {
        labelEl.textContent = shortcutMode.buttonText
      } else {
        toggle.textContent = shortcutMode.buttonText
      }
      toggle.setAttribute(.ariaLabel, shortcutMode.ariaLabel)
      toggle.setAttribute(data("shortcut-mode"), shortcutMode.storageValue)
    }

    private func setShortcutMode(
      _ mode: KeyboardShortcuts.SearchShortcutMode, persist: Bool, notify: Bool
    ) {
      shortcutMode = mode
      if persist {
        let saved = localStorage.trySetItem(KeyboardShortcuts.storageKey, mode.storageValue)
        shortcutModeInMemoryOnly = !saved
      }
      syncShortcutButton()
      if notify {
        document.dispatchEvent(
          CustomEvent(type: KeyboardShortcuts.shortcutChangeEvent, detail: mode.storageValue))
      }
    }

    private func currentShortcutMode() -> KeyboardShortcuts.SearchShortcutMode {
      switch localStorage.tryGetItem(KeyboardShortcuts.storageKey) {
      case .value(let raw):
        let parsed = KeyboardShortcuts.parseSearchShortcutMode(raw)
        if parsed != shortcutMode {
          setShortcutMode(parsed, persist: false, notify: false)
        }
        return parsed
      case .missing:
        if !shortcutModeInMemoryOnly && shortcutMode != .slash {
          setShortcutMode(.slash, persist: false, notify: false)
        }
        return shortcutMode
      case .unavailable:
        return shortcutMode
      }
    }

    private func ensureStatusElement(in typeahead: DOM.Element) -> DOM.Element {
      if let existing = typeahead.querySelector(".typeahead-search-status") {
        return existing
      }
      let status = document.createElement(.div)
      let formID = typeahead.querySelector(".typeahead-search-form")?.getAttribute("id") ?? ""
      if !stringIsEmpty(formID) {
        status.setAttribute("id", stringJoin([formID, "-status"], separator: ""))
      }
      status.className = "typeahead-search-status"
      status.setAttribute("role", "status")
      status.setAttribute("aria-live", "polite")
      status.setAttribute("aria-atomic", "true")
      status.setAttribute(data("status"), TypeaheadSearchStatus.idle.dataStatus)
      if let form = typeahead.querySelector(".typeahead-search-form") {
        form.appendChild(status)
      } else {
        typeahead.appendChild(status)
      }
      return status
    }

    private func setSearchStatus(_ status: TypeaheadSearchStatus, in typeahead: DOM.Element) {
      let statusEl = ensureStatusElement(in: typeahead)
      let oldChildren = statusEl.querySelectorAll(":scope > *")
      statusEl.innerHTML = ""
      for child in oldChildren {
        child.forgetIfDetached()
      }
      statusEl.setAttribute(data("status"), status.dataStatus)

      switch status {
      case .idle:
        break
      case .pending, .results, .empty:
        statusEl.textContent = status.message
      case .error:
        let messageSpan = document.createElement(.span)
        messageSpan.className = "typeahead-search-status-text"
        messageSpan.textContent = status.message
        statusEl.appendChild(messageSpan)

        let retryButton = document.createElement(.button)
        retryButton.setAttribute("type", "button")
        retryButton.className = "search-menu-retry"
        retryButton.textContent = "Retry"
        statusEl.appendChild(retryButton)
      }
    }

    private func clearResultsMenu(in typeahead: DOM.Element) {
      if let existing = typeahead.querySelector(".typeahead-search-menu") {
        existing.innerHTML = ""
        existing.removeAttribute(data("results-query"))
        existing.removeAttribute(data("results-generation"))
        setResultsMenuOpen(existing, false)
      }
      typeahead.dispatchEvent(CustomEvent(type: "typeahead-menu-updated", detail: ""))
    }

    private func dismissResultsMenu(in typeahead: DOM.Element) {
      if let menu = typeahead.querySelector(".typeahead-search-menu") {
        setResultsMenuOpen(menu, false)
      }
      typeahead.dispatchEvent(CustomEvent(type: "typeahead-menu-dismissed", detail: ""))
    }

    private func setResultsMenuOpen(_ menu: DOM.Element, _ open: Bool) {
      if open {
        menu.removeAttribute("hidden")
      } else {
        menu.setAttribute(.hidden, "")
        for item in menu.querySelectorAll(".menu-item-view[aria-selected='true'], .menu-item-selected") {
          _ = item.classList.remove("menu-item-selected")
          item.setAttribute(.ariaSelected, false)
        }
      }
      _ = menu.dataset["open"] = open ? "true" : "false"
      if let typeahead = menu.closest(".search-menu-typeahead"),
        let input = typeahead.querySelector("input")
      {
        input.setAttribute("aria-expanded", open ? "true" : "false")
        if !open {
          input.removeAttribute("aria-activedescendant")
        }
      }
    }

    private func setBodySearchMenuOpen(_ open: Bool) {
      _ = document.body.dataset["searchMenuOpen"] = open ? "true" : "false"
    }

    public func hydrate() {
      // Listen for search trigger clicks (navbar button and home trigger)
      let searchTriggers = document.querySelectorAll("[data-search-trigger=\"true\"]")
      for searchTrigger in searchTriggers {
        _ = searchTrigger.addEventListener(.click) { [self] event in
          event.preventDefault()
          self.toggleMenu()
        }
      }

      if let closeButton = document.querySelector("[data-search-menu=\"true\"] .search-menu-close") {
        _ = closeButton.addEventListener(.click) { [self] event in
          event.preventDefault()
          self.closeMenu()
        }
      }

      switch localStorage.tryGetItem(KeyboardShortcuts.storageKey) {
      case .value(let raw):
        setShortcutMode(KeyboardShortcuts.parseSearchShortcutMode(raw), persist: false, notify: false)
      case .missing, .unavailable:
        setShortcutMode(.slash, persist: false, notify: false)
      }

      if let shortcutToggle = document.querySelector(
        "[data-search-menu=\"true\"] .search-menu-shortcut-toggle"
      ) {
        _ = shortcutToggle.addEventListener(.click) { [self] event in
          event.preventDefault()
          let nextMode = self.currentShortcutMode().next
          self.setShortcutMode(nextMode, persist: true, notify: true)
        }
      }

      _ = document.addEventListener("search-shortcut-change") { [self] event in
        let raw = decodeSearchDetail(event.detail)
        let parsed = KeyboardShortcuts.parseSearchShortcutMode(raw)
        if parsed != self.shortcutMode {
          self.setShortcutMode(parsed, persist: false, notify: false)
        }
      }

      let typeaheadElements = document.querySelectorAll(".search-menu-typeahead")
      for typeahead in typeaheadElements {
        hydrateTypeahead(typeahead)
      }

      document.addEventListener(.keydown) { [self] event in
        let key = event.key

        // Open menu using user-configured global shortcut (default: '/' or Cmd/Ctrl+K)
        if !self.isMenuOpen && !event.defaultPrevented && !SheetMotion.hasBlockingTopLayerOverlay() {
          let isEditable = KeyboardShortcuts.isEditable(event.target)
            || KeyboardShortcuts.isEditable(document.activeElement)
          if KeyboardShortcuts.shouldOpenSearch(
            key: key,
            metaKey: event.metaKey,
            ctrlKey: event.ctrlKey,
            altKey: event.altKey,
            mode: self.currentShortcutMode(),
            isEditable: isEditable
          ) {
            event.preventDefault()
            self.openMenu()
          }
        }

        if self.isMenuOpen && (stringEquals(key, "Escape") || stringEquals(key, "Esc")) {
          event.preventDefault()
          event.stopPropagation()
          self.closeMenu()
        } else if self.isMenuOpen && stringEquals(key, "Tab") {
          self.trapTab(event)
        }
      }

      // Close menu when clicking backdrop
      if let backdrop = document.querySelector("[data-search-menu-backdrop=\"true\"]") {
        _ = backdrop.addEventListener(.click) { [self] _ in
          self.closeMenu()
        }
      }

      // Close search when ellipsis menu opens (event from NavbarHydration)
      _ = document.addEventListener("ellipsis-menu-opened") { [self] _ in
        if self.isMenuOpen { self.closeMenu() }
      }

      // Replay an early Search click/tap made before client.wasm finished starting.
      if let pending = document.documentElement.getAttribute("data-early-action"),
        stringEquals(pending, "search")
      {
        document.documentElement.removeAttribute("data-early-action")
        if !self.isMenuOpen {
          if self.lastInvoker == nil {
            self.lastInvoker = document.querySelector("[data-search-trigger=\"true\"] button")
              ?? document.querySelector("[data-search-trigger=\"true\"]")
          }
          self.openMenu()
        }
      }

      // Hydrate search functionality (already done above)

      // Close typeahead dropdown when clicking outside the typeahead
      document.addEventListener(.click) { event in
        let target = event.target
        for typeahead in typeaheadElements {
          guard typeahead.querySelector(".typeahead-search-menu") != nil else { continue }
          var el = target
          var inside = false
          while let current = el {
            if current.id == typeahead.id { inside = true; break }
            el = current.parentElement
          }
          if !inside {
            self.dismissResultsMenu(in: typeahead)
            if !self.isMenuOpen {
              self.setBodySearchMenuOpen(false)
            }
          }
        }
      }

      // Tab switching for search category
      let tabButtons = document.querySelectorAll(".search-menu-tabs [role='tab']")

      // Read localStorageKey and tab configs from container
      guard let container = document.querySelector("[data-search-menu-container=\"true\"]") else { return }
      let lsKey = container.dataset["localStorageKey"] ?? "search-tab"
      let rawTabConfigs = container.dataset["tabConfigs"] ?? "{}"

      let applyTabConfig: @Sendable (String, DOM.Element) -> Void = { [self] tabName, container in
        self.searchEndpoint = self.extractJSONValue(rawTabConfigs, tabName, "searchEndpoint") ?? "/api/search"
        self.searchField = self.extractJSONValue(rawTabConfigs, tabName, "searchField") ?? "q"
        self.resultUrlBase = self.extractJSONValue(rawTabConfigs, tabName, "resultUrlBase") ?? "/results"
        self.resultTextKey = self.extractJSONValue(rawTabConfigs, tabName, "resultTextKey") ?? "text"
        self.resultSubtextKey = self.extractJSONValue(rawTabConfigs, tabName, "resultSubtextKey") ?? "language"
        self.resultVoiceNamesKey = self.extractJSONValue(rawTabConfigs, tabName, "resultVoiceNamesKey") ?? "voiceNames"
        self.resultHomographKey = self.extractJSONValue(rawTabConfigs, tabName, "resultHomographKey") ?? "homograph"
        self.resultColorKey = self.extractJSONValue(rawTabConfigs, tabName, "resultColorKey") ?? "color"

        _ = container.dataset["searchEndpoint"] = self.searchEndpoint
        _ = container.dataset["searchField"] = self.searchField
        _ = container.dataset["resultUrlBase"] = self.resultUrlBase
        _ = container.dataset["resultTextKey"] = self.resultTextKey
        _ = container.dataset["resultSubtextKey"] = self.resultSubtextKey
        _ = container.dataset["resultVoiceNamesKey"] = self.resultVoiceNamesKey
        _ = container.dataset["resultHomographKey"] = self.resultHomographKey
        _ = container.dataset["resultColorKey"] = self.resultColorKey

        if let panel = container.querySelector("[role='tabpanel']") {
          panel.setAttribute("aria-labelledby", stringJoin(["search-menu-tab-", tabName], separator: ""))
        }
      }

      // Single shared handler for both pointer and keyboard (ArrowLeft/ArrowRight/Home/End)
      // tab activation dispatched by TabsView.
      if let tabsElement = container.querySelector(".search-menu-tabs") {
        _ = tabsElement.addEventListener("update:active") { [self] event in
          let tabName = decodeSearchDetail(event.detail)
          guard !stringIsEmpty(tabName) else { return }
          let tabChanged = !stringEquals(tabName, self.currentTabName)
          self.currentTabName = tabName
          applyTabConfig(tabName, container)

          if let typeahead = container.querySelector(".search-menu-typeahead"),
             let input = typeahead.querySelector("input") as? HTML.HTMLInputElement
          {
            if stringEquals(tabName, "biblio-records") || stringEquals(tabName, "lexico-records") {
              input.setAttribute("placeholder", "Search title")
            }

            if tabChanged {
              self.searchSequence += 1
              self.clearResultsMenu(in: typeahead)
              let query = input.value
              if self.isMenuOpen && !stringIsEmpty(query) {
                self.performSearch(query: query, typeahead: typeahead)
              } else {
                self.setSearchStatus(.idle, in: typeahead)
              }
            }
          }
        }
      }

      // Initialize config from saved tab or initial active tab (TabsHydration restores
      // the visual selection via localStorageKey).
      let initialTab = container.querySelector(".search-menu-tabs")?.getAttribute(data("active-tab")) ?? ""
      if !stringIsEmpty(initialTab) {
        self.currentTabName = initialTab
        applyTabConfig(initialTab, container)
      }
      if let savedTab = localStorage.getItem(lsKey), !stringIsEmpty(savedTab) {
        for btn in tabButtons {
          if stringEquals(btn.getAttribute(data("tab-name")) ?? "", savedTab) {
            self.currentTabName = savedTab
            applyTabConfig(savedTab, container)
            if let typeahead = container.querySelector(".search-menu-typeahead"),
               let input = typeahead.querySelector("input") as? HTML.HTMLInputElement,
               stringEquals(savedTab, "biblio-records") || stringEquals(savedTab, "lexico-records")
            {
              input.setAttribute("placeholder", "Search title")
            }
            break
          }
        }
      }

    }

    private func hydrateTypeahead(_ typeahead: DOM.Element) {
      // Read configuration from data attributes on the search menu container
      guard let container = document.querySelector("[data-search-menu-container=\"true\"]") else {
        return
      }
      searchField = container.dataset["searchField"] ?? ""
      if stringEquals(searchField, "") { searchField = "q" }

      searchEndpoint = container.dataset["searchEndpoint"] ?? ""
      if stringEquals(searchEndpoint, "") { searchEndpoint = "/api/search" }

      resultUrlBase = container.dataset["resultUrlBase"] ?? ""
      if stringEquals(resultUrlBase, "") { resultUrlBase = "/results" }

      resultTextKey = container.dataset["resultTextKey"] ?? "title"
      resultSubtextKey = container.dataset["resultSubtextKey"] ?? "subtitle"
      resultVoiceNamesKey = container.dataset["resultVoiceNamesKey"] ?? "voiceNames"
      resultHomographKey = container.dataset["resultHomographKey"] ?? "homograph"
      resultColorKey = container.dataset["resultColorKey"] ?? "color"

      // Ensure input exists but we don't need the reference
      guard typeahead.querySelector("input") != nil else {
        return
      }

      // Click on the form area re-shows the dropdown only if it currently holds
      // results belonging to the live query and input generation
      if let form = typeahead.querySelector(".typeahead-search-form") {
        _ = form.addEventListener(.click) { [self] _ in
          if let menu = typeahead.querySelector(".typeahead-search-menu"), menu.firstElementChild != nil {
            let liveQuery = (typeahead.querySelector("input") as? HTML.HTMLInputElement)?.value ?? ""
            let resultsQuery = menu.getAttribute(data("results-query")) ?? ""
            let liveGen = typeahead.getAttribute(data("input-generation")) ?? ""
            let resultsGen = menu.getAttribute(data("results-generation")) ?? ""
            let genMatches = stringIsEmpty(resultsGen) || stringEquals(liveGen, resultsGen)
            if !stringIsEmpty(liveQuery) && stringEquals(liveQuery, resultsQuery) && genMatches {
              self.setResultsMenuOpen(menu, true)
              typeahead.dispatchEvent(CustomEvent(type: "typeahead-menu-reopened", detail: liveQuery))
            }
          }
        }
      }

      // Synchronously invalidate in-flight requests and clear status on input edit
      typeahead.addEventListener("typeahead-input-changed") { [self] _ in
        self.searchSequence += 1
        self.setSearchStatus(.idle, in: typeahead)
      }

      // Retry failed search requests via delegated click on `.search-menu-retry`
      _ = typeahead.addEventListener(.click) { [self] (event: Event) in
        guard let target = event.target, target.closest(".search-menu-retry") != nil else { return }
        event.preventDefault()
        event.stopPropagation()
        if let input = typeahead.querySelector("input") {
          input.focus(DOM.FocusOptions(preventScroll: true))
        }
        let liveQuery = (typeahead.querySelector("input") as? HTML.HTMLInputElement)?.value ?? ""
        guard !stringIsEmpty(liveQuery) else {
          self.setSearchStatus(.idle, in: typeahead)
          return
        }
        self.performSearch(query: liveQuery, typeahead: typeahead)
      }

      // Listen for custom 'typeahead-input' event from TypeaheadSearchInstance
      typeahead.addEventListener("typeahead-input") { [self] event in
        let query = event.detail

        guard !stringIsEmpty(query) else {
          self.searchSequence += 1
          self.clearResultsMenu(in: typeahead)
          self.setSearchStatus(.idle, in: typeahead)
          return
        }

        self.performSearch(query: query, typeahead: typeahead)
      }

      typeahead.addEventListener("search-result-click") { [self] event in
        let value = event.detail
        _ = value  // Suppress unused warning if logic is pending

        // Close the search menu when a result is clicked
        self.closeMenu()
      }

      typeahead.addEventListener("typeahead-submit") { [self] event in
        let query = event.detail

        if stringIsEmpty(query) {
          if LinkView.isSafeURL(resultUrlBase) {
            window.location.href = resultUrlBase
          }
          return
        }
        let encodedQuery = SearchMenuQuery.encodeForTransport(query)
        let targetUrl = stringJoin([resultUrlBase, "?", searchField, "=", encodedQuery], separator: "")
        if LinkView.isSafeURL(targetUrl) {
          window.location.href = targetUrl
        }
      }
    }

    private func performSearch(query: String, typeahead: DOM.Element) {
      guard isMenuOpen else { return }
      // Preserve the exact live query for response validation and result tagging;
      // normalize/percent-encode only for URL transport.
      let originalQuery = query
      let inputGeneration = typeahead.getAttribute(data("input-generation")) ?? ""
      let encodedQuery = SearchMenuQuery.encodeForTransport(originalQuery)

      let url = stringJoin([searchEndpoint, "?", searchField, "=", encodedQuery], separator: "")
      searchSequence += 1
      let sequence = searchSequence
      setSearchStatus(.pending, in: typeahead)

      typeahead.fetch(url) { [self] (jsonString: String?) in
        guard sequence == self.searchSequence && self.isMenuOpen else { return }
        let liveQuery = (typeahead.querySelector("input") as? HTML.HTMLInputElement)?.value ?? ""
        guard SearchMenuQuery.matchesLive(originatingQuery: originalQuery, liveQuery: liveQuery) else { return }
        let liveGeneration = typeahead.getAttribute(data("input-generation")) ?? ""
        guard stringEquals(liveGeneration, inputGeneration) else { return }
        guard let json = jsonString, let results = self.parseSearchResponse(json) else {
          self.clearResultsMenu(in: typeahead)
          self.setSearchStatus(.error, in: typeahead)
          return
        }

        self.updateTypeaheadMenu(
          typeahead: typeahead, results: results, query: originalQuery, generation: inputGeneration)
      }
    }

    /// Extract a string value from a JSON object keyed by tab name.
    /// JSON format: {"tabName":{"key":"value",...}}
    /// Uses structural top-level JSON parsing (no cross-object theft, full escape decoding).
    private func extractJSONValue(_ json: String, _ tabName: String, _ key: String) -> String? {
      for (memberKey, rawTab) in jsonObjectMembers(json) {
        if stringEquals(memberKey, tabName) {
          guard let value = extractJSONString(rawTab, key: key), !stringIsEmpty(value) else {
            return nil
          }
          return value
        }
      }
      return nil
    }

    private func updateTypeaheadMenu(
      typeahead: DOM.Element, results: [SearchMenuResponseItem], query: String, generation: String
    ) {
      if results.isEmpty {
        clearResultsMenu(in: typeahead)
        setSearchStatus(.empty, in: typeahead)
        return
      }

      let limitedResults = Array(results.prefix(16))

      let menu: DOM.Element
      if let existing = typeahead.querySelector(".typeahead-search-menu") {
        menu = existing
        _ = menu.classList.add("search-menu-results")
      } else {
        menu = document.createElement(.div)
        let formID = typeahead.querySelector(".typeahead-search-form")?.getAttribute("id") ?? ""
        if !stringIsEmpty(formID) {
          menu.setAttribute("id", stringJoin([formID, "-listbox"], separator: ""))
        }
        menu.className = "typeahead-search-menu search-menu-results"
        menu.setAttribute(.role, .listbox)
        menu.setAttribute("aria-label", "Search results")
        _ = menu.dataset["open"] = "false"
        typeahead.appendChild(menu)
      }
      menu.setAttribute(data("results-query"), query)
      if !stringIsEmpty(generation) {
        menu.setAttribute(data("results-generation"), generation)
      } else {
        menu.removeAttribute(data("results-generation"))
      }
      setResultsMenuOpen(menu, true)

      menu.innerHTML = ""

      // Each row's meta by the clash rule, against the rows drawn with it.
      let metas = RecordLabelView.metas(
        limitedResults.map {
          RecordLabelView.Entry(
            language: $0.subtext, title: $0.text, type: $0.type, voiceNames: $0.voiceNames, homograph: $0.homograph)
        })

      // Create new menu items using DOM API
      for (index, result) in limitedResults.enumerated() {
        let item = document.createElement(.div)
        // Its own id, for the input's aria-activedescendant.
        item.setAttribute("id", "search-menu-result-\(index)")
        let isBiblioResult = stringEquals(resultUrlBase, "/biblio-records")
        item.className = isBiblioResult
          ? "menu-item-view search-menu-result search-menu-biblio-result"
          : "menu-item-view search-menu-result"
        item.setAttribute(data("value"), result.text)
        let resultColor: String
        if stringEquals(result.color, "green") {
          resultColor = "green"
        } else if stringEquals(result.color, "red") {
          resultColor = "red"
        } else {
          resultColor = "blue"
        }
        item.setAttribute(data("color"), resultColor)
        item.setAttribute(.role, .option)
        item.setAttribute(.tabindex, -1)

        // Its own path, as the answer gives it (JSON writes its slashes
        // "\/"): two records of one title differ only there.
        let href = stringReplace(result.url, "\\/", "/")
        if LinkView.isSafeURL(href) {
          item.setAttribute(data("url"), href)
        }

        // Two rows, the same for both kinds, as every record is offered
        // (a gloss's title too): its language › what the result IS (its
        // title), as a breadcrumb; then its class, and its voice names and
        // homograph number only where they tell it from another row
        // (`RecordLabelView.metas`).
        let holder = document.createElement(.span)
        holder.innerHTML = RecordLabelView(
          context: stringIsEmpty(result.subtext) ? "—" : result.subtext, text: result.text,
          meta: metas[index],
          class: "menu-item-text search-menu-result-text"
        ).render()
        if let textContent = holder.firstElementChild {
          item.appendChild(textContent)
          holder.forgetIfDetached()
        } else {
          holder.forgetIfDetached()
          continue
        }

        menu.appendChild(item)
      }

      // Dispatch event for TypeaheadSearchInstance to re-scan menu items
      typeahead.dispatchEvent(CustomEvent(type: "typeahead-menu-updated", detail: query))
      setSearchStatus(.results(limitedResults.count), in: typeahead)

      // Lock body scroll when dropdown is shown
      if !results.isEmpty {
        setBodySearchMenuOpen(true)
      }
    }

    private func parseSearchResponse(_ json: String) -> [SearchMenuResponseItem]? {
      SearchMenuResponse.parse(
        json,
        textKey: resultTextKey,
        subtextKey: resultSubtextKey,
        voiceNamesKey: resultVoiceNamesKey,
        homographKey: resultHomographKey,
        colorKey: resultColorKey
      )
    }

    private func toggleMenu() {
      if isMenuOpen {
        closeMenu()
      } else {
        openMenu()
      }
    }

    private func setBackgroundInert(_ inert: Bool, relativeTo overlay: DOM.Element?) {
      if !inert {
        for element in document.querySelectorAll("[data-search-menu-inert='true']") {
          element.removeAttribute("inert")
          element.removeAttribute(data("search-menu-inert"))
        }
        return
      }
      guard let overlay else { return }
      var current: DOM.Element? = overlay
      while let node = current, let parent = node.parentElement {
        if node.id == document.body.id || parent.id == document.documentElement.id { break }
        for sibling in parent.querySelectorAll(":scope > *") {
          if sibling.id == node.id { continue }
          if sibling.hasAttribute("inert") { continue }
          sibling.setAttribute("inert", "")
          sibling.setAttribute(data("search-menu-inert"), "true")
        }
        current = parent
      }
    }

    private func trapTab(_ event: Event) {
      guard let overlay = document.querySelector("[data-search-menu=\"true\"]"),
        let container = overlay.querySelector("[data-search-menu-container=\"true\"]")
      else { return }
      let focusable = container.querySelectorAll(
        "button:not([disabled]):not([tabindex=\"-1\"]), a[href]:not([tabindex=\"-1\"]), area[href]:not([tabindex=\"-1\"]), summary:not([tabindex=\"-1\"]), input:not([disabled]):not([type=\"hidden\"]):not([tabindex=\"-1\"]), select:not([disabled]):not([tabindex=\"-1\"]), textarea:not([disabled]):not([tabindex=\"-1\"]), [contenteditable]:not([contenteditable=\"false\"]):not([tabindex=\"-1\"]), [tabindex]:not([tabindex=\"-1\"])"
      ).filter { el in
        if el.closest("[hidden], [inert]") != nil { return false }
        if let rect = el.getBoundingClientRect(), rect.width == 0 && rect.height == 0 { return false }
        return true
      }
      guard !focusable.isEmpty else {
        event.preventDefault()
        return
      }
      let first = focusable[0]
      let last = focusable[focusable.count - 1]
      guard let active = document.activeElement, container.contains(active) else {
        event.preventDefault()
        (event.shiftKey ? last : first).focus()
        return
      }
      if event.shiftKey {
        if active.id == first.id {
          event.preventDefault()
          last.focus()
        }
      } else if active.id == last.id {
        event.preventDefault()
        first.focus()
      }
    }

    private func openMenu() {
      // Remember the scroll position and invoker so dismissing Search restores
      // reading position and focus without snapping back to the top of the page.
      if !isMenuOpen {
        savedScrollX = window.scrollX
        savedScrollY = window.scrollY
        hasSavedScroll = true
      }
      if let active = document.activeElement, active.closest("[data-search-menu='true']") == nil {
        lastInvoker = active
      }
      _ = currentShortcutMode()
      // Signal ellipsis menu to close (NavbarHydration listens)
      document.dispatchEvent(CustomEvent(type: "search-menu-opened", detail: "{}"))

      // Instant scroll so leftover page/menu scroll can’t peek under the panel.
      window.scrollTo(0, 0, behavior: .auto)

      isMenuOpen = true
      menuTransitionGeneration += 1
      let generation = menuTransitionGeneration

      if let menu = document.querySelector("[data-search-menu=\"true\"]") {
        menu.removeAttribute("inert")
        menu.removeAttribute("aria-hidden")
        setBackgroundInert(true, relativeTo: menu)

        menu.scrollTop = 0
        if let container = menu.querySelector("[data-search-menu-container=\"true\"]") {
          container.scrollTop = 0
        }

        _ = menu.dataset["state"] = "opening"

        // Use requestAnimationFrame to ensure initial state is rendered before animating
        window.requestAnimationFrame { [self] in
          guard generation == self.menuTransitionGeneration && self.isMenuOpen else { return }
          _ = menu.dataset["state"] = "open"
        }

        // Prevent body scroll
        setBodySearchMenuOpen(true)

        // Focus the search input after animation starts
        window.setTimeout(100) { [self] in
          guard generation == self.menuTransitionGeneration && self.isMenuOpen else { return }
          if let input = menu.querySelector("input") {
            input.focus()
          }
        }
      }
    }

    private func closeMenu() {
      document.dispatchEvent(CustomEvent(type: "search-menu-closed", detail: "{}"))

      isMenuOpen = false
      searchSequence += 1
      menuTransitionGeneration += 1
      let generation = menuTransitionGeneration

      setBackgroundInert(false, relativeTo: nil)

      if let menu = document.querySelector("[data-search-menu=\"true\"]") {
        menu.setAttribute(.ariaHidden, true)
        menu.setAttribute("inert", "")
        _ = menu.dataset["state"] = "closing"

        // Hide menu after animation
        window.setTimeout(250) { [self] in
          guard generation == self.menuTransitionGeneration && !self.isMenuOpen else { return }
          _ = menu.dataset["state"] = "closed"
        }

        // Re-enable body scroll before restoring saved scroll coordinates.
        setBodySearchMenuOpen(false)

        // Unified reset synchronizes input value, Clear button, pending timers,
        // request generation, listbox results, and status region.
        if let typeahead = menu.querySelector(".search-menu-typeahead") {
          typeahead.dispatchEvent(CustomEvent(type: "search-reset", detail: "blur"))
        } else if let input = menu.querySelector("input") {
          (input as? HTML.HTMLInputElement)?.value = ""
          input.blur()
        }
      } else {
        setBodySearchMenuOpen(false)
      }

      if hasSavedScroll {
        let scrollX = savedScrollX
        let scrollY = savedScrollY
        hasSavedScroll = false
        savedScrollX = 0
        savedScrollY = 0
        window.scrollTo(scrollX, scrollY, behavior: .auto)
      }

      if let invoker = lastInvoker {
        lastInvoker = nil
        if invoker.isConnected && invoker.closest("[inert], [hidden]") == nil {
          invoker.focus(DOM.FocusOptions(preventScroll: true))
        }
      }
    }
  }
#endif
