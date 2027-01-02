import CSSBuilder
import CSSOMBuilder
import DesignTokens
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import WebTypes

#if SERVER
  import Foundation
#elseif CLIENT
  import WebAPIs
#endif

/// A Combobox is a text input with a list of suggestions below it (the
/// WAI-ARIA combobox pattern, list autocomplete): one field in which the
/// reader types, the suggestions narrowing as they type. Choosing one takes
/// it; a value no suggestion names is kept as typed. It stands where a
/// dropdown with an "Other" choice and a second field to name it stood: a
/// field whose values are usually on a list and sometimes are not (a
/// provider, a holding institution, a genre).
///
/// What it posts (`name`, on a hidden input whose id is `id`) is the chosen
/// suggestion's value, or the typed text when it names none—a typed text
/// equal to a suggestion's name, letter case aside, is that suggestion.
///
/// The suggestions are its own (`options`), or a server's (`searchURL`):
/// typing asks `searchURL?q=…` (debounced; a late answer to an earlier query
/// is dropped) and shows the suggestions of the ComboboxView the answer
/// holds, its own again for an empty query. While the latest query's
/// answer is on its way, the list under the field typed in shows a wait
/// under the suggestions of its own that match, and one that fails says so
/// in the wait's place, as a dropdown's does (`OptionsStatusView`); the next
/// keystroke, or the next open, asks again. An earlier query's answer, or
/// its failure, says nothing.
///
/// Built on both sides: a list's rows clone it, and the client may build
/// one. `build()` stays embedded-safe (stringIsEmpty/stringEquals).
public struct ComboboxView: HTMLContent {
  /// One suggestion: its value (what is posted), its name (what is shown
  /// and typed), what it belongs to (a breadcrumb before its name), a
  /// second line (`altDisplay`), its depth in a grouped list.
  public typealias Option = DropdownView.DropdownOption

  public enum ValidationStatus: String, Sendable {
    case `default`
    case error
  }

  let id: String
  let name: String
  let labelText: String
  /// The field's name for a screen reader where no label is drawn (a
  /// query row read as a sentence); ignored when `label` is given.
  let ariaLabel: String?
  let optional: Bool
  let optionalFlag: String
  /// What stands after the label's text (and its "(optional)"), before its
  /// tooltip: a record page's reference marks. Not label text.
  let labelMarks: [DOM.Node]
  let tooltip: String?
  let options: [Option]
  /// The value it holds: a suggestion's value, or text as typed.
  let selectedValue: String
  let placeholder: String
  let startIcon: String?
  let required: Bool
  let disabled: Bool
  let status: ValidationStatus
  /// How many suggestions show before the list scrolls; nil for the
  /// standard height.
  let visibleItemLimit: Int?
  /// Where it asks for suggestions, when the server holds too many to send.
  let searchURL: String?
  /// A line after the suggestions that is not one: what the list leaves out
  /// ("Showing the first 100.", `PaginationView.perList`). A search's answer
  /// brings its own.
  let note: String?
  /// The id of the form its value submits with, when it sits outside it.
  let form: String?
  let `class`: String

  public init(
    id: String,
    name: String,
    label: String = "",
    ariaLabel: String? = nil,
    optional: Bool = false,
    optionalFlag: String = "(optional)",
    labelMarks: [DOM.Node] = [],
    tooltip: String? = nil,
    options: [Option] = [],
    selectedValue: String = "",
    placeholder: String = "",
    startIcon: String? = nil,
    required: Bool = false,
    disabled: Bool = false,
    status: ValidationStatus = .default,
    visibleItemLimit: Int? = nil,
    searchURL: String? = nil,
    note: String? = nil,
    form: String? = nil,
    class: String = ""
  ) {
    self.id = id
    self.name = name
    self.labelText = label
    self.ariaLabel = ariaLabel
    self.optional = optional
    self.optionalFlag = optionalFlag
    self.labelMarks = labelMarks
    self.tooltip = tooltip
    self.options = options
    self.selectedValue = selectedValue
    self.placeholder = placeholder
    self.startIcon = startIcon
    self.required = required
    self.disabled = disabled
    self.status = status
    self.visibleItemLimit = visibleItemLimit
    self.searchURL = searchURL
    self.note = note
    self.form = form
    self.`class` = `class`
  }

  /// The suggestion a value is, when it is one.
  private var chosen: Option? {
    options.first { stringEquals($0.value, selectedValue) }
  }

  public func build() -> DOM.Node {
    let inputID = "\(id)-input"
    let listboxID = "\(id)-listbox"
    let labelID = "\(id)-label"
    let text = chosen?.display ?? selectedValue
    let hasLabel = !stringIsEmpty(labelText)
    var attributes: [(String, String)] = [
      ("role", "combobox"),
      ("aria-autocomplete", "list"),
      ("aria-expanded", "false"),
      ("autocomplete", "off"),
      ("autocapitalize", "off"),
      ("spellcheck", "false"),
      ("data-combobox-input", "true"),
    ]
    if !disabled {
      attributes.append(("aria-controls", listboxID))
    }
    if hasLabel {
      attributes.append(("aria-labelledby", labelID))
    } else if let ariaLabel {
      attributes.append(("aria-label", ariaLabel))
    }
    let hidden = input()
      .type(.hidden)
      .id(id)
      .name(name)
      .value(selectedValue)
      .disabled(disabled)
      .data("combobox-value", true)
      .data("initial-value", selectedValue)
    return div {
      if hasLabel {
        label {
          span { labelText }
            .class("combobox-label-text")
          if optional {
            span { optionalFlag }
              .class("combobox-optional-flag")
              .data("optional-flag", true)
          }
          labelMarks
          if let tooltip {
            TooltipView(tooltip: tooltip, placement: .bottom) {
              IconView(icon: { size in InfoIconView(size: size) }, size: lineHeightSmall22)
            }
          }
        }
        .for(inputID)
        .id(labelID)
        .class("combobox-label")
      }

      div {
        TextInputView(
          id: inputID,
          name: "",
          placeholder: placeholder,
          value: text,
          type: .text,
          status: { if case .error = status { return .error }; return .default }(),
          disabled: disabled,
          required: required,
          startIcon: startIcon,
          form: form,
          inputAttributes: attributes
        )

        // Shows every suggestion, whatever is typed; not a stop in the tab
        // order (the arrow keys open the list from the field).
        let toggle = button {
          // At the box's end: the line's height, as a dropdown's chevron is.
          AnimatedUpDownChevronView(id: "combobox-\(id)", expanded: false, size: lineHeightSmall22)
        }
        .type(.button)
        .class("combobox-toggle")
        .tabindex(-1)
        .ariaLabel("Show suggestions")
        .ariaExpanded(false)
        .disabled(disabled)
        .data("combobox-toggle", true)
        if !disabled { toggle.ariaControls(listboxID) } else { toggle }

        // The list, under the field: omitted when disabled, as DropdownView does.
        if !disabled {
          div {
            ul {
              for (i, option) in options.enumerated() {
                Self.option(option, id: "\(id)-option-\(i)", chosen: stringEquals(option.value, selectedValue))
              }
            }
            .id(listboxID)
            .class("combobox-listbox")
            .role(.listbox)
            .ariaLabelledby(hasLabel ? labelID : nil)
            .ariaLabel(hasLabel ? nil : ariaLabel)
            .data("combobox-listbox", true)

            if let note {
              div { note }
                .class("combobox-note")
                .data("combobox-note", true)
            }

            // A search on its way from the server, or failed: said under the
            // suggestions it shows, a search's note before it.
            if !stringIsEmpty(searchURL ?? "") {
              OptionsStatusView()
            }
          }
          .class("combobox-menu")
          .data("combobox-menu", true)
          .data("open", false)
        }
      }
      .class("combobox-input-wrapper")

      // Last, so what a form draws under the field (its diff) goes after it.
      if let form { hidden.form(form) } else { hidden }
    }
    .class(stringIsEmpty(`class`) ? "combobox-view" : "combobox-view \(`class`)")
    .data("combobox", true)
    .data("search-url", searchURL ?? "")
    .data("disabled", disabled)
    .data("has-visible-limit", visibleItemLimit != nil ? "true" : "false")
    .style {
      // This combobox's list height, per instance: the shared rule for a
      // limited list reads it.
      if let visibleItemLimit {
        customProperty(
          "--combobox-visible-limit-height",
          calc(visibleItemLimit * ButtonView.ButtonSize.large.minSize).value)
      }

      selector("&") {
        display(.flex)
        flexDirection(.column)
        gap(spacing8)
        width(perc(100))
        minWidth(0)
      }
      // The label as every field's: LabelView's, which TextInputView and
      // DropdownView draw too.
      descendant(".combobox-label") {
        display(.flex)
        alignItems(.center)
        gap(spacing8)
      }
      descendant(".combobox-label-text") {
        fontFamily(typographyFontSans)
        fontSize(fontSizeMedium16)
        fontWeight(fontWeightSemiBold)
        color(colorBase)
      }
      descendant(".combobox-optional-flag") {
        fontFamily(typographyFontSans)
        fontSize(fontSizeMedium16)
        fontWeight(fontWeightNormal)
        color(colorSubtle)
      }
      descendant(".combobox-input-wrapper") {
        position(.relative)
        minWidth(0)
      }
      // Room for the toggle at the field's end.
      descendant(".combobox-input-wrapper .text-input-input") {
        paddingInlineEnd(calc(spacing12 + fontSizeMedium16 + spacing8))
      }
      // The toggle the field's full height, its icon where a field's end
      // icon sits: 12 inside the border.
      descendant(".combobox-toggle") {
        position(.absolute)
        insetBlockStart(0)
        insetBlockEnd(0)
        insetInlineEnd(0)
        display(.flex)
        alignItems(.center)
        justifyContent(.center)
        width(calc(borderWidthBase + spacing12 + fontSizeMedium16 + spacing12))
        padding(0)
        color(colorSubtle)
        backgroundColor(backgroundColorTransparent)
        border(.none)
        cursor(cursorBaseHover)
      }
      selector("& .combobox-toggle:disabled", ":where([data-disabled-region='true']) & .combobox-toggle") {
        color(colorDisabled)
        cursor(cursorNotAllowed)
      }
      // The list, as a dropdown's menu: under the field, as wide as it.
      // Scroll on the menu itself (matching `DropdownView`) so `.combobox-note`
      // sits at the very bottom of the scroll rather than consuming 48px of
      // the 300px viewport on row 1.
      descendant(".combobox-menu") {
        position(.absolute)
        top(perc(100))
        insetInlineStart(0)
        insetInlineEnd(0)
        marginBlockStart(spacing4)
        backgroundColor(backgroundColorBase)
        border(borderWidthBase, .solid, borderColorSubtle)
        borderRadius(borderRadiusBase)
        zIndex(zIndexDropdown)
        display(.none)
        maxHeight(px(300))
        overflowY(.auto)
        overflowX(.hidden)
      }
      descendant(".combobox-menu[data-open='true']") {
        display(.block)
      }
      selector("&[data-has-visible-limit='true'] .combobox-menu") {
        maxHeight(`var`("--combobox-visible-limit-height") as CSS.Length)
      }
      descendant(".combobox-listbox") {
        listStyle(.none)
        margin(0)
        padding(0)
      }
      descendant(".combobox-option") {
        display(.flex)
        flexDirection(.column)
        justifyContent(.center)
        gap(spacing4)
        // A row: 8 on every side, at least the large control's 48 (user,
        // 2026-10-21), as the field it hangs from.
        minHeight(ButtonView.ButtonSize.large.minSize)
        padding(spacing8)
        fontFamily(typographyFontSans)
        fontSize(fontSizeMedium16)
        lineHeight(lineHeightSmall22)
        color(colorBase)
        backgroundColor(backgroundColorTransparent)
        cursor(cursorBaseHover)
        boxSizing(.borderBox)
      }
      // A suggestion wraps to as many lines as it needs: a tap takes it,
      // nothing is cut or faded.
      descendant(".combobox-option-display-text") {
        minWidth(0)
        whiteSpace(.normal)
        overflowWrap(.anywhere)
      }
      descendant(".combobox-option-alt-text") {
        fontSize(fontSizeMedium16)
        color(colorSubtle)
        whiteSpace(.normal)
        overflowWrap(.anywhere)
      }
      descendant(".combobox-option-display-text .breadcrumb-label-context") {
        color(colorSubtle)
      }
      descendant(".combobox-option-alt-text .breadcrumb-separator-view") {
        color(colorSubtle)
      }
      descendant(".combobox-option .breadcrumb-separator-view .chevron-right-icon-view") {
        height(fontSizeMedium16).important()
      }
      descendant(".combobox-option[data-depth='0'] .combobox-option-display-text") {
        fontWeight(fontWeightSemiBold)
      }
      descendant(".combobox-option[data-depth='1']") {
        paddingInlineStart(spacing32)
      }
      descendant(".combobox-option[data-hidden='true']") {
        display(.none)
      }
      // The one it holds, the one the arrow keys are on, the one under the
      // pointer: the dropdown's highlight.
      selector(
        "& .combobox-option[data-chosen='true']", "& .combobox-option[aria-selected='true']",
        "& .combobox-option:hover"
      ) {
        backgroundColor(backgroundColorBlue)
        color(colorOnSolid)
      }
      selector(
        "& .combobox-option[data-chosen='true'] *", "& .combobox-option[aria-selected='true'] *",
        "& .combobox-option:hover *"
      ) {
        color(colorOnSolid).important()
      }
      descendant(".combobox-note") {
        display(.flex)
        alignItems(.center)
        padding(spacing8)
        minHeight(ButtonView.ButtonSize.large.minSize)
        boxSizing(.borderBox)
        fontFamily(typographyFontSans)
        fontSize(fontSizeMedium16)
        lineHeight(lineHeightSmall22)
        color(colorSubtle)
        borderBlockStart(borderWidthBase, .solid, borderColorSubtle)
      }
      descendant(".combobox-note[data-hidden='true']") {
        display(.none)
      }
      ButtonView.phoneStepRowCSS(".combobox-option", ".combobox-note")
    }
  }

  /// Returns the UTF-8 byte length (1, 2, or 3) of a Unicode `White_Space`
  /// scalar starting at `bytes[index]`, or `0` when not whitespace.
  private static func leadingWhitespaceLength(in bytes: [UInt8], at index: Int) -> Int {
    let b0 = bytes[index]
    if b0 == 0x20 || (b0 >= 0x09 && b0 <= 0x0D) { return 1 }
    if b0 == 0xC2, index + 1 < bytes.count {
      let b1 = bytes[index + 1]
      if b1 == 0xA0 || b1 == 0x85 { return 2 }
      return 0
    }
    if index + 2 < bytes.count {
      let b1 = bytes[index + 1]
      let b2 = bytes[index + 2]
      if b0 == 0xE1 && b1 == 0x9A && b2 == 0x80 { return 3 }
      if b0 == 0xE2 {
        if b1 == 0x80 && ((b2 >= 0x80 && b2 <= 0x8A) || b2 == 0xA8 || b2 == 0xA9 || b2 == 0xAF) {
          return 3
        }
        if b1 == 0x81 && b2 == 0x9F { return 3 }
      }
      if b0 == 0xE3 && b1 == 0x80 && b2 == 0x80 { return 3 }
    }
    return 0
  }

  /// Returns the UTF-8 byte length (1, 2, or 3) of a Unicode `White_Space`
  /// scalar ending at `bytes[end - 1]`, or `0` when not whitespace.
  private static func trailingWhitespaceLength(in bytes: [UInt8], start: Int, end: Int) -> Int {
    let last = bytes[end - 1]
    if last == 0x20 || (last >= 0x09 && last <= 0x0D) { return 1 }
    if end - start >= 2, bytes[end - 2] == 0xC2, (last == 0xA0 || last == 0x85) { return 2 }
    if end - start >= 3 {
      let b0 = bytes[end - 3]
      let b1 = bytes[end - 2]
      if b0 == 0xE1 && b1 == 0x9A && last == 0x80 { return 3 }
      if b0 == 0xE2 {
        if b1 == 0x80 && ((last >= 0x80 && last <= 0x8A) || last == 0xA8 || last == 0xA9 || last == 0xAF) {
          return 3
        }
        if b1 == 0x81 && last == 0x9F { return 3 }
      }
      if b0 == 0xE3 && b1 == 0x80 && last == 0x80 { return 3 }
    }
    return 0
  }

  /// Trims leading and trailing Unicode `White_Space` identically on server
  /// and embedded WASM client (including U+00A0 NBSP, U+202F narrow NBSP,
  /// U+3000 ideographic space, and line/paragraph separators).
  public static func trimWhitespace(_ text: String) -> String {
    let bytes = Array(text.utf8)
    var start = 0
    while start < bytes.count {
      let step = leadingWhitespaceLength(in: bytes, at: start)
      if step == 0 { break }
      start += step
    }
    if start >= bytes.count { return "" }
    var end = bytes.count
    while end > start {
      let step = trailingWhitespaceLength(in: bytes, start: start, end: end)
      if step == 0 { break }
      end -= step
    }
    if start == 0 && end == bytes.count { return text }
    return String(decoding: bytes[start..<end], as: UTF8.self)
  }

  /// Unicode-normalized, case-folded search key for human-language combobox
  /// matching. Server and embedded WASM builds apply the same Unicode
  /// whitespace trim before NFC + Unicode lowercase folding; client delegates
  /// case folding to `WebAPIs.stringCaseFold` so `_swift_stdlib_getNormData`
  /// is never referenced.
  public static func searchKey(_ text: String) -> String {
    let trimmed = trimWhitespace(text)
    if stringIsEmpty(trimmed) { return "" }
    #if SERVER
      return trimmed
        .precomposedStringWithCanonicalMapping
        .lowercased()
        .precomposedStringWithCanonicalMapping
    #elseif CLIENT
      return WebAPIs.stringCaseFold(trimmed)
    #else
      return stringLowercased(trimmed)
    #endif
  }

  /// Whether a suggestion with `display`, optional `altDisplay`, and optional
  /// `context` matches `query` under Unicode NFC case-folded substring matching.
  /// An empty or whitespace-only query matches every suggestion.
  public static func matches(
    query: String,
    display: String,
    altDisplay: String? = nil,
    context: String? = nil
  ) -> Bool {
    let foldedNeedle = searchKey(query)
    if stringIsEmpty(foldedNeedle) { return true }
    if stringContains(searchKey(display), foldedNeedle) { return true }
    if let altDisplay {
      let foldedAlt = searchKey(altDisplay)
      if !stringIsEmpty(foldedAlt) && stringContains(foldedAlt, foldedNeedle) {
        return true
      }
    }
    if let context {
      let foldedContext = searchKey(context)
      if !stringIsEmpty(foldedContext) && stringContains(foldedContext, foldedNeedle) {
        return true
      }
    }
    return false
  }

  /// Resolves a typed string against local `options`: when the Unicode-trimmed
  /// typed text equals an option's display text under Unicode NFC case-folding,
  /// returns that option's underlying `value` (keeping original display text
  /// and underlying identifiers separate); otherwise returns the trimmed typed
  /// text.
  public static func resolveValue(typed text: String, options: [Option]) -> String {
    let trimmed = trimWhitespace(text)
    if stringIsEmpty(trimmed) { return "" }
    let foldedTyped = searchKey(trimmed)
    for option in options {
      if stringEquals(searchKey(option.display), foldedTyped) {
        return option.value
      }
    }
    return trimmed
  }

  /// One suggestion of the list, `id` its element's id.
  public static func option(_ option: Option, id: String, chosen: Bool) -> DOM.Node {
    var item = li {
      span {
        if !option.contextSegments.isEmpty {
          BreadcrumbLabelView(contexts: option.contextSegments, text: option.display)
        } else if let context = option.context {
          BreadcrumbLabelView(context: context, text: option.display)
        } else {
          option.display
        }
      }
      .class("combobox-option-display-text")
      if !stringIsEmpty(option.kind) || !option.metaSegments.isEmpty {
        span {
          if !stringIsEmpty(option.kind) {
            option.kind
            if !option.metaSegments.isEmpty {
              "\u{00A0}\u{00B7}\u{00A0}"
            }
          }
          for (index, segment) in option.metaSegments.enumerated() {
            if index > 0 {
              "\u{00A0}"
              BreadcrumbSeparatorView()
              " "
            }
            segment
          }
        }
        .class("combobox-option-alt-text")
      } else if let alt = option.altDisplay, !stringIsEmpty(alt) {
        span { alt }
          .class("combobox-option-alt-text")
      }
    }
    .id(id)
    .class("combobox-option")
    .role(.option)
    .ariaSelected(false)
    .data("combobox-option", true)
    .data("value", option.value)
    .data("display", option.display)
    .data("display-fold", searchKey(option.display))

    item = item
      .data("kind", option.kind)
      .data("context", option.context ?? "")
      .data("context-segments", stringJoin(option.contextSegments, separator: "\u{1F}"))
      .data("meta-segments", stringJoin(option.metaSegments, separator: "\u{1F}"))
      .data("alt-display", option.altDisplay ?? "")
      .data("depth", option.depth.map { intToString($0) } ?? "")
      .data("chosen", chosen)
      .data("hidden", false)

    if let context = option.context {
      let foldedContext = searchKey(context)
      if !stringIsEmpty(foldedContext) {
        item = item.data("context-fold", foldedContext)
      }
    } else if !option.contextSegments.isEmpty {
      let foldedSegments = searchKey(stringJoin(option.contextSegments, separator: " "))
      if !stringIsEmpty(foldedSegments) {
        item = item.data("context-fold", foldedSegments)
      }
    }
    if let alt = option.altDisplay {
      let foldedAlt = searchKey(alt)
      if !stringIsEmpty(foldedAlt) {
        item = item.data("alt-display-fold", foldedAlt)
      }
    }
    return item
  }
}

#if SERVER
  extension ComboboxView {
    /// A combobox of menu items: each item's label its name (its value when
    /// it has none), its description its second line.
    public init(
      id: String,
      name: String,
      menuItems: [MenuItemView.MenuItemData],
      selectedValue: String = "",
      placeholder: String = "",
      startIcon: String? = nil,
      disabled: Bool = false,
      status: ValidationStatus = .default,
      visibleItemLimit: Int? = nil,
      class: String = ""
    ) {
      self.init(
        id: id,
        name: name,
        options: menuItems.map {
          Option(value: $0.value, display: $0.label ?? $0.value, altDisplay: $0.description)
        },
        selectedValue: selectedValue,
        placeholder: placeholder,
        startIcon: startIcon,
        disabled: disabled,
        status: status,
        visibleItemLimit: visibleItemLimit,
        class: `class`
      )
    }
  }
#endif

#if CLIENT
  /// One combobox on the page: its field, its list, what it posts.
  private final class ComboboxInstance: @unchecked Sendable {
    fileprivate let root: DOM.Element
    private var lifecycle: FilterControlLifecycle
    private let field: DOM.Element
    private let hidden: DOM.Element
    private let menu: DOM.Element
    private let listbox: DOM.Element
    private let toggle: DOM.Element?
    private let chevron: AnimatedUpDownChevronInstance?
    /// Its own suggestions, as the page drew them.
    private let own: [DOM.Element]
    private let ownNote: DOM.Element?
    /// The suggestions the list holds now: its own, or a search's.
    private var shown: [DOM.Element]
    /// A search's answer, in the list in place of its own.
    private var results: [DOM.Element] = []
    private var resultNote: DOM.Element?
    private let searchURL: String
    private var searchTimer: Int32 = 0
    /// Which query is the latest: an answer overtaken by a later one is
    /// dropped.
    private var searchState = ComboboxSearch()
    /// What it says under the suggestions it shows (`OptionsStatusView`):
    /// the wait for, or the failure of, the latest query's answer. Nil
    /// where it searches nothing.
    private let status: DOM.Element?
    /// Whether the latest query's answer is on its way.
    private var searchBusy = false
    /// Whether the latest query's answer failed.
    private var searchFailed = false
    private var isOpen = false
    /// Remote results reuse HTML ids by position. A press belongs to one node.
    private var pressed: Int32?
    /// The suggestion the arrow keys are on, in `shown`; -1 for none.
    private var active = -1
    /// Initial selected ID and display text preserved separately from
    /// `<input type="hidden">`'s mutable `value` attribute so native form
    /// resets restore both inputs and chosen markers together.
    private let initialValue: String
    private let initialText: String

    init?(root: DOM.Element) {
      guard let field = root.querySelector("[data-combobox-input='true']"),
        let hidden = root.querySelector("[data-combobox-value='true']"),
        let menu = root.querySelector("[data-combobox-menu='true']"),
        let listbox = root.querySelector("[data-combobox-listbox='true']")
      else { return nil }
      self.root = root
      self.lifecycle = FilterControlLifecycle(initiallyConnected: root.isConnected)
      self.field = field
      self.hidden = hidden
      self.menu = menu
      self.listbox = listbox
      toggle = root.querySelector("[data-combobox-toggle='true']")
      chevron = root.querySelector(".animated-up-down-chevron-view").flatMap {
        AnimatedUpDownChevronFactory.from(element: $0)
      }
      own = Array(listbox.querySelectorAll("[data-combobox-option='true']"))
      ownNote = root.querySelector("[data-combobox-note='true']")
      status = menu.querySelector(":scope > .options-status-view")
      shown = own
      searchURL = root.getAttribute(data("search-url")) ?? ""
      if let recorded = hidden.getAttribute(data("initial-value")) {
        initialValue = recorded
      } else {
        let currentHidden = (hidden as? HTML.HTMLInputElement)?.value ?? ""
        initialValue = currentHidden
        hidden.setAttribute(data("initial-value"), currentHidden)
      }
      if let attr = field.getAttribute("value") {
        initialText = attr
      } else {
        initialText = Self.display(of: initialValue, among: own)
      }
      showValue()
      bind()
    }

    private var text: String {
      (field as? HTML.HTMLInputElement)?.value ?? ""
    }

    private var value: String {
      (hidden as? HTML.HTMLInputElement)?.value ?? ""
    }

    /// The field showing what its value input holds where the page drew
    /// another, as a dropdown's trigger does (`DropdownView`). A browser that
    /// restores a page's form state (a tab reopened or brought back, a
    /// history entry; Firefox on a reload) puts the hidden value back before
    /// the page hydrates, never the field's text (`autocomplete="off"`): the
    /// field read empty while it posted the value put back, and a kept
    /// draft's restore, finding that value already there, wrote nothing
    /// (Submit Testament's voice Name and genres, user 2026-11-05). Its own
    /// suggestion's name where the value is one, else the value as typed.
    private func showValue() {
      let current = value
      let typed = text
      let defaultText = field.getAttribute("value") ?? ""
      // Preserve edits made to the visible input before secondary hydration
      // ran (including intentionally clearing a preselected value to empty)
      // instead of overwriting them with the stale hidden input value.
      if !stringEquals(typed, defaultText) {
        let resolved = Self.valueOf(typed, among: own)
        if !stringEquals(resolved, current) {
          (hidden as? HTML.HTMLInputElement)?.value = resolved
        }
        for option in own {
          let chosen = !stringIsEmpty(resolved) && stringEquals(option.getAttribute(data("value")) ?? "", resolved)
          option.setAttribute(data("chosen"), chosen)
        }
        return
      }
      guard !stringEquals(Self.valueOf(typed, among: own), current) else { return }
      (field as? HTML.HTMLInputElement)?.value = Self.display(of: current, among: own)
      for option in own {
        let chosen = !stringIsEmpty(current) && stringEquals(option.getAttribute(data("value")) ?? "", current)
        option.setAttribute(data("chosen"), chosen)
      }
    }

    /// The name a value shows by: its suggestion's, among `options`, where
    /// it is one; the value itself (text as typed) where it is none.
    static func display(of value: String, among options: [DOM.Element]) -> String {
      guard !stringIsEmpty(value) else { return "" }
      for option in options where stringEquals(option.getAttribute(data("value")) ?? "", value) {
        return option.getAttribute(data("display")) ?? value
      }
      return value
    }

    fileprivate var isConnected: Bool { root.isConnected }

    fileprivate func shouldPrune() -> Bool {
      lifecycle.shouldPrune(isConnected: isConnected)
    }

    fileprivate func isInside(_ target: DOM.Element) -> Bool {
      root.id == target.id || target.contains(root)
    }

    fileprivate func shouldDispose(in target: DOM.Element) -> Bool {
      lifecycle.shouldDispose(targetMatches: isInside(target), isConnected: isConnected)
    }

    fileprivate func dispose() {
      guard lifecycle.markDisposed() else { return }
      cancelSearch()
      close()
      Self.opened.removeAll { $0.number == number }
      root.removeAttribute(data("hydrated"))
    }

    /// Comboboxes whose menu is open now; at most one in practice.
    nonisolated(unsafe) fileprivate static var opened: [ComboboxInstance] = []
    nonisolated(unsafe) private static var listening = false
    nonisolated(unsafe) private static var made = 0
    private lazy var number: Int = {
      Self.made += 1
      return Self.made
    }()

    fileprivate func isOwned(by form: DOM.Element) -> Bool {
      FieldValidationHydration.owner(of: hidden)?.id == form.id
    }

    /// Reconciles hidden value, visible text, and chosen markers on an
    /// uncancelled native reset of the owning form while cancelling any
    /// pending search and closing the menu.
    fileprivate func handleFormReset() {
      guard !lifecycle.disposed else { return }
      cancelSearch()
      close()
      (hidden as? HTML.HTMLInputElement)?.value = initialValue
      (field as? HTML.HTMLInputElement)?.value = initialText
      for option in own {
        let chosen = !stringIsEmpty(initialValue) && stringEquals(option.getAttribute(data("value")) ?? "", initialValue)
        option.setAttribute(data("chosen"), chosen)
      }
      filter("")
    }

    private static func listen() {
      guard !listening else { return }
      listening = true
      _ = document.addEventListener(.click) { event in
        guard let target = event.target else { return }
        for box in opened where box.isOpen && !box.root.contains(target) {
          box.close()
        }
      }
      _ = window.addEventListener(
        "reset",
        { event in
          guard !event.defaultPrevented,
            let form = event.target,
            stringEquals(form.tagName, "FORM")
          else { return }
          ComboboxHydration.handleFormReset(form)
        },
        capture: false)
    }

    private func bind() {
      // Delegate option mousedown/click once on the listbox instead of 2 FFI
      // listeners per option.
      _ = listbox.addEventListener(.mousedown) { [self] event in
        guard let option = event.target?.closest("[data-combobox-option='true']") else { return }
        // Keep focus on the input so a scrollable ancestor (e.g. a modal
        // dialog body) cannot steal focus and close the listbox on focusout
        // before click fires.
        event.preventDefault()
        self.pressed = option.id
      }
      _ = listbox.addEventListener(.click) { [self] event in
        guard let option = event.target?.closest("[data-combobox-option='true']") else { return }
        defer { self.pressed = nil }
        guard self.isOpen, option.id == self.pressed, !self.isHidden(option) else { return }
        self.choose(option)
      }

      _ = field.addEventListener(.input) { [self] _ in
        self.typed()
      }
      _ = field.addEventListener(.keydown) { [self] event in
        self.key(event)
      }
      // A click on the label focuses the field and opens nothing, as a
      // native select's label does: the browser would pass it on to the
      // field as a click, which opens the list. One that ends selecting the
      // label's words (to copy them) leaves the focus alone: in the field it
      // would drop the selection.
      // A link in the label's words (a claimed field's) is a link: it leads
      // where it points, the field left alone.
      if let label = root.querySelector(".combobox-label") {
        _ = label.addEventListener(.click) { [self] event in
          if let target = event.target, let _ = target.closest("a[href]") { return }
          event.preventDefault()
          if let selection = window.getSelection(), !selection.isCollapsed { return }
          self.field.focus()
        }
      }
      // A click or tap in the field opens the list, as the toggle does: on a
      // phone it is the only way to see what is on it.
      // Text typed and left there (no suggestion's name) narrows the list
      // again as it did while it was typed (user, 2026-11-10): every
      // suggestion only for an empty field or one holding a suggestion.
      _ = field.addEventListener(.click) { [self] _ in
        if !self.isOpen { self.open(all: !self.isNarrowing) }
      }
      _ = field.addEventListener(.focusout) { [self] event in
        if let next = event.payload.relatedTarget, self.root.contains(next) { return }
        self.close()
      }
      if let toggle {
        // The field keeps the focus, and with it the keyboard.
        _ = toggle.addEventListener(.mousedown) { event in
          event.preventDefault()
        }
        _ = toggle.addEventListener(.click) { [self] _ in
          if self.isOpen {
            self.close()
            self.field.focus()
          } else {
            self.field.focus()
            self.open(all: true)
          }
        }
      }
      // A press in the list keeps the focus in the field.
      _ = menu.addEventListener(.mousedown) { event in
        event.preventDefault()
      }
      Self.listen()
    }

    /// The reader typed: what it posts follows at once, and the list
    /// narrows to what matches.
    private func typed() {
      // A server's suggestion is taken only by choosing it: namesakes read
      // alike, and a name typed is the name typed.
      commit(value: Self.valueOf(text, among: own))
      // Typed elsewhere and written here (a tree row's value box, which
      // mirrors this field), it takes the text and opens nothing: the list
      // opens under the field being typed in (user, 2026-11-02). A search
      // out for the text it had is no more.
      guard isTypedIn else {
        cancelSearch()
        close()
        return
      }
      if stringIsEmpty(searchURL) {
        filter(text)
        setActive(-1)
        if visibleCount() > 0 { open(all: false) } else { close() }
      } else {
        search(ComboboxView.trimWhitespace(text))
      }
    }

    /// Reads a pre-folded `data-*-fold` attribute when present and non-empty,
    /// lazily folding the raw attribute via `ComboboxView.searchKey` for
    /// dynamically fetched or client-injected options lacking pre-folded keys.
    private static func foldedAttribute(
      _ foldedKey: String,
      fallback rawKey: String,
      on option: DOM.Element
    ) -> String {
      if let folded = option.getAttribute(data(foldedKey)), !stringIsEmpty(folded) {
        return folded
      }
      if let raw = option.getAttribute(data(rawKey)) {
        let folded = ComboboxView.searchKey(raw)
        if !stringIsEmpty(folded) {
          return folded
        }
      }
      return ""
    }

    /// A typed text is the suggestion it names, letter case and canonical
    /// normalization aside (Unicode NFC case-folding); any other is itself,
    /// Unicode-trimmed.
    private static func valueOf(_ text: String, among options: [DOM.Element]) -> String {
      let typed = ComboboxView.trimWhitespace(text)
      if stringIsEmpty(typed) { return "" }
      let foldedTyped = ComboboxView.searchKey(typed)
      for option in options {
        let optionFold = foldedAttribute("display-fold", fallback: "display", on: option)
        if stringEquals(optionFold, foldedTyped) {
          return option.getAttribute(data("value")) ?? typed
        }
      }
      return typed
    }

    private func filter(_ query: String) {
      let foldedNeedle = ComboboxView.searchKey(query)
      let matchAll = stringIsEmpty(foldedNeedle)
      for option in shown {
        let matches: Bool
        if matchAll {
          matches = true
        } else {
          let displayFold = Self.foldedAttribute("display-fold", fallback: "display", on: option)
          if stringContains(displayFold, foldedNeedle) {
            matches = true
          } else {
            let altFold = Self.foldedAttribute("alt-display-fold", fallback: "alt-display", on: option)
            if !stringIsEmpty(altFold) && stringContains(altFold, foldedNeedle) {
              matches = true
            } else {
              let contextFold = Self.foldedAttribute("context-fold", fallback: "context", on: option)
              matches = !stringIsEmpty(contextFold) && stringContains(contextFold, foldedNeedle)
            }
          }
        }
        option.setAttribute(data("hidden"), !matches)
      }
    }

    private func visibleCount() -> Int {
      var count = 0
      for option in shown where !isHidden(option) { count += 1 }
      return count
    }

    private func isHidden(_ option: DOM.Element) -> Bool {
      stringEquals(option.getAttribute(data("hidden")) ?? "", "true")
    }

    private func key(_ event: Event) {
      let key = event.key
      if stringEquals(key, "ArrowDown") {
        event.preventDefault()
        if !isOpen {
          open(all: !isNarrowing)
          if event.altKey { return }
        }
        move(1)
      } else if stringEquals(key, "ArrowUp") {
        event.preventDefault()
        if !isOpen {
          open(all: !isNarrowing)
          if event.altKey { return }
        }
        move(-1)
      } else if stringEquals(key, "Enter") {
        // An open list takes the Enter: a suggestion the keys are on is
        // chosen, and none closes the list with the text as typed. A closed
        // one lets the form have it.
        guard isOpen else { return }
        event.preventDefault()
        if active >= 0 {
          choose(shown[active])
        } else {
          close()
        }
      } else if stringEquals(key, "Escape") {
        if isOpen {
          event.preventDefault()
          event.stopPropagation()
          close()
        } else if searchTimer != 0 || searchBusy {
          cancelSearch()
        } else if !stringIsEmpty(text), root.closest("dialog") == nil {
          // Outside a dialog, a second Escape clears the field; inside a dialog
          // Escape closes the dialog directly (one Escape per visible layer).
          event.preventDefault()
          event.stopPropagation()
          (field as? HTML.HTMLInputElement)?.value = ""
          commit(value: "")
          if stringIsEmpty(searchURL) { filter("") } else { search("") }
        }
      } else if stringEquals(key, "Tab") {
        // Leaving with the keys on a suggestion takes it; the focus goes on.
        if isOpen && active >= 0 { choose(shown[active]) }
        close()
      }
    }

    /// Whether the text in the field is the reader's own typing rather than
    /// a suggestion's name: a list opened then shows what matches it.
    private var isNarrowing: Bool {
      guard !stringIsEmpty(ComboboxView.trimWhitespace(text)) else { return false }
      for option in own + results where stringEquals(option.getAttribute(data("value")) ?? "", value) {
        return false
      }
      return true
    }

    /// Opens the list: every suggestion (`all`), or those matching the text.
    private func open(all: Bool) {
      let currentQuery = ComboboxView.trimWhitespace(text)
      if searchState.hasResponse && !searchState.matches(currentQuery) { cancelSearch() }
      if !stringIsEmpty(searchURL) && isNarrowing && !searchState.matches(currentQuery) {
        // Asked again after a failure too: its next open asks again.
        search(currentQuery, keepOpen: true)
      } else if searchFailed {
        // Nothing to ask (the text is a suggestion's name): the failure
        // said no more.
        searchFailed = false
        showStatus()
      }
      // A server's suggestions already match the text, as the server
      // matches it (diacritics aside): none is hidden again here.
      filter(all || searchState.matches(currentQuery) ? "" : text)
      reveal()
    }

    /// Shows the list: the suggestions it holds, and under them a search's
    /// wait or failure (`OptionsStatusView`); nothing when it has none of
    /// them to show.
    private func reveal() {
      guard visibleCount() > 0 || resultNote != nil || searchBusy || searchFailed else { return }
      lifecycle.noteConnected(isConnected)
      pressed = nil
      isOpen = true
      if !Self.opened.contains(where: { $0.number == number }) { Self.opened.append(self) }
      menu.setAttribute(data("open"), true)
      field.setAttribute("aria-expanded", "true")
      toggle?.setAttribute("aria-expanded", "true")
      chevron?.setState(expanded: true, animated: true)
      // The one it holds in view.
      for (i, option) in shown.enumerated() where stringEquals(option.getAttribute(data("chosen")) ?? "", "true") {
        scroll(to: i)
      }
    }

    /// Whether the field has the focus: the list opens under the field
    /// being typed in.
    private var isTypedIn: Bool {
      guard let active = document.activeElement else { return false }
      return active.id == field.id
    }

    private func close() {
      pressed = nil
      setActive(-1)
      // Dismissing via Escape, outside click, focusout, or Tab cancels any
      // pending debounce and invalidates in-flight remote searches so a late
      // success or error can never reopen the dismissed menu.
      if searchTimer != 0 || searchBusy {
        cancelSearch()
      }
      guard isOpen else { return }
      isOpen = false
      Self.opened.removeAll { $0.number == number }
      menu.setAttribute(data("open"), false)
      field.setAttribute("aria-expanded", "false")
      toggle?.setAttribute("aria-expanded", "false")
      chevron?.setState(expanded: false, animated: true)
    }

    /// Moves the keys' place `delta` suggestions on, among those shown,
    /// round from the last to the first.
    private func move(_ delta: Int) {
      let count = shown.count
      guard count > 0 else { return }
      var next = active
      var steps = 0
      repeat {
        if next < 0 {
          next = delta > 0 ? 0 : count - 1
        } else {
          next = ((next + delta) % count + count) % count
        }
        steps += 1
      } while isHidden(shown[next]) && steps <= count
      if isHidden(shown[next]) { return }
      setActive(next)
      scroll(to: next)
    }

    private func setActive(_ index: Int) {
      if active >= 0 && active < shown.count {
        shown[active].setAttribute("aria-selected", "false")
      }
      active = index
      if index >= 0 && index < shown.count {
        let option = shown[index]
        option.setAttribute("aria-selected", "true")
        field.setAttribute("aria-activedescendant", option.getAttribute("id") ?? "")
      } else {
        field.removeAttribute("aria-activedescendant")
      }
    }

    private func scroll(to index: Int) {
      let option = shown[index]
      let top = option.offsetTop - listbox.offsetTop
      let bottom = top + option.offsetHeight
      let height = Double(listbox.clientHeight)
      if top < listbox.scrollTop {
        listbox.scrollTop = top
      } else if bottom > listbox.scrollTop + height {
        listbox.scrollTop = bottom - height
      }
    }

    /// Takes a suggestion: its name in the field, its value posted; a
    /// search still out for what was typed is no more.
    private func choose(_ option: DOM.Element) {
      (field as? HTML.HTMLInputElement)?.value = option.getAttribute(data("display")) ?? ""
      commit(value: option.getAttribute(data("value")) ?? "")
      cancelSearch()
      close()
      filter("")
    }

    /// Posts `value` and says so (a `change` on the hidden input), when it
    /// is new; marks the suggestion it is.
    private func commit(value next: String) {
      for option in own + results {
        let chosen = !stringIsEmpty(next) && stringEquals(option.getAttribute(data("value")) ?? "", next)
        option.setAttribute(data("chosen"), chosen)
      }
      guard !stringEquals(next, value) else { return }
      (hidden as? HTML.HTMLInputElement)?.value = next
      hidden.dispatchEvent(.change)
    }

    /// Asks the server for the suggestions matching `query`, shortly: each
    /// key typed restarts the wait, and only the latest query's answer is
    /// shown. From the key on, the list under the field typed in shows the
    /// wait under its own suggestions that match, until that answer is in;
    /// one that fails says so in the wait's place, those suggestions kept,
    /// and the next key asks again. An earlier query's answer, or its
    /// failure, says nothing and ends no wait.
    private func search(_ query: String, keepOpen: Bool = false) {
      if searchTimer != 0 {
        clearTimeout(searchTimer)
        searchTimer = 0
      }
      let asked = searchState.begin()
      setActive(-1)
      // Remove the previous query's DOM options immediately: reopening
      // during the debounce must never make them selectable again.
      showOwn()
      searchFailed = false
      searchBusy = !stringIsEmpty(query)
      showStatus()
      if stringIsEmpty(query) {
        close()
        return
      }
      filter(query)
      if isTypedIn || keepOpen { reveal() } else { close() }
      let url = stringJoin(
        [searchURL, stringContains(searchURL, "?") ? "&q=" : "?q=", encodeURIComponent(query)], separator: "")
      searchTimer = setTimeout(250) { [self] in
        self.searchTimer = 0
        guard !self.lifecycle.disposed, self.root.isConnected, asked == self.searchState.sequence, self.isOpen else {
          return
        }
        let answer = document.createElement(.div)
        answer.loadFragment(url) { [self] ok in
          defer { answer.forgetIfDetached() }
          // Overtaken by a later query, disposed, or dismissed while in flight.
          guard !self.lifecycle.disposed, self.root.isConnected, asked == self.searchState.sequence, self.isOpen else {
            return
          }
          self.searchBusy = false
          let current = ComboboxView.trimWhitespace(self.text)
          if ok, self.searchState.receive(query: query, sequence: asked, currentQuery: current) {
            self.showStatus()
            self.show(answer)
            return
          }
          // Failed while the text is still what was asked (why is the
          // bridge's to log): said under the suggestions it shows, in the
          // list under the field typed in. The text moved on without
          // asking: nothing to say.
          self.searchFailed = !ok && stringEquals(query, current)
          self.showStatus()
          if self.searchFailed && self.isTypedIn && self.isOpen {
            self.reveal()
          } else if self.visibleCount() == 0 {
            self.close()
          }
        }
      }
    }

    /// Says the latest query's wait or failure under the suggestions it
    /// shows (`OptionsStatusView`).
    private func showStatus() {
      OptionsStatusView.show(searchFailed ? .failed : (searchBusy ? .busy : .idle), in: status)
    }

    /// No search out any more: a late answer to it is dropped, and nothing
    /// waits or fails.
    private func cancelSearch() {
      if searchTimer != 0 {
        clearTimeout(searchTimer)
        searchTimer = 0
      }
      // Even an empty server answer replaced the local list and its note.
      if searchState.hasResponse { showOwn() }
      _ = searchState.begin()
      searchBusy = false
      searchFailed = false
      showStatus()
    }

    /// A note at the end of the list, before what it says under it.
    private func putNote(_ note: DOM.Element) {
      if let status { menu.insertBefore(note, status) } else { menu.appendChild(note) }
    }

    /// A search's suggestions, in the list in place of its own.
    /// `own` options and `ownNote` stay connected in the DOM hidden via
    /// `data-hidden="true"` so `loader.js`'s microtask `scheduleForgetDetachedChildren`
    /// never destroys their handles when search results are shown.
    private func show(_ answer: DOM.Element) {
      setActive(-1)
      for option in results {
        option.remove()
        option.forgetIfDetached()
      }
      if let oldNote = resultNote {
        oldNote.remove()
        oldNote.forgetIfDetached()
      }
      for option in own { option.setAttribute(data("hidden"), true) }
      ownNote?.setAttribute(data("hidden"), true)
      resultNote = nil
      let prefix = stringJoin([listbox.getAttribute("id") ?? "", "-result-"], separator: "")
      var found: [DOM.Element] = []
      for (i, option) in answer.querySelectorAll("[data-combobox-option='true']").enumerated() {
        option.setAttribute("id", stringJoin([prefix, intToString(i)], separator: ""))
        option.setAttribute(data("hidden"), false)
        option.setAttribute(
          data("chosen"), !stringIsEmpty(value) && stringEquals(option.getAttribute(data("value")) ?? "", value))
        listbox.appendChild(option)
        found.append(option)
      }
      if let note = answer.querySelector("[data-combobox-note='true']") {
        putNote(note)
        resultNote = note
      }
      results = found
      shown = found
      if isTypedIn && isOpen && (found.count > 0 || resultNote != nil) {
        open(all: true)
      } else {
        close()
      }
    }

    /// Its own suggestions back in the list, in place of a search's; the
    /// list left open or shut as it is.
    private func showOwn() {
      setActive(-1)
      for option in results {
        option.remove()
        option.forgetIfDetached()
      }
      if let oldNote = resultNote {
        oldNote.remove()
        oldNote.forgetIfDetached()
      }
      resultNote = nil
      results = []
      ownNote?.setAttribute(data("hidden"), false)
      shown = own
      filter("")
    }
  }

  /// A combobox built on the client—a filter bar's row added or switched to
  /// a combobox field—bound as it is made unless `deferHydration` is true.
  public enum ComboboxFactory {
    public static func createElement(
      id: String, name: String, label: String, options: [ComboboxView.Option], value: String, searchURL: String,
      class: String = "", deferHydration: Bool = false
    ) -> DOM.Element {
      let element = renderDetachedElement(ComboboxView(
        id: id, name: name, ariaLabel: label, options: options, selectedValue: value, placeholder: label,
        searchURL: stringIsEmpty(searchURL) ? nil : searchURL, class: `class`
      ).render())
      if !deferHydration {
        ComboboxHydration.hydrate(element: element)
      }
      return element
    }
  }

  /// Every combobox on the page, and those a fragment brings in later.
  public enum ComboboxHydration {
    private static nonisolated(unsafe) var instances: [ComboboxInstance] = []
    /// The comboboxes bound, by element: a row cloned from one is a new
    /// element, bound when it arrives.
    private static nonisolated(unsafe) var bound: [Int32] = []

    public static func hydrateIfPresent() {
      hydrate(in: document.body)
    }

    private static func prune() {
      var keptInstances: [ComboboxInstance] = []
      var keptBound: [Int32] = []
      keptInstances.reserveCapacity(instances.count)
      keptBound.reserveCapacity(bound.count)
      for instance in instances {
        if instance.shouldPrune() {
          instance.dispose()
          continue
        }
        keptInstances.append(instance)
        keptBound.append(instance.root.id)
      }
      instances = keptInstances
      bound = keptBound
      var keptOpened: [ComboboxInstance] = []
      keptOpened.reserveCapacity(ComboboxInstance.opened.count)
      for opened in ComboboxInstance.opened {
        if opened.shouldPrune() {
          opened.dispose()
        } else {
          keptOpened.append(opened)
        }
      }
      ComboboxInstance.opened = keptOpened
    }

    /// Disposes any combobox instances at or inside `root` (and prunes already
    /// disconnected instances) before `root` is removed from the DOM.
    public static func dispose(in root: DOM.Element) {
      var keptInstances: [ComboboxInstance] = []
      var keptBound: [Int32] = []
      keptInstances.reserveCapacity(instances.count)
      keptBound.reserveCapacity(bound.count)
      for instance in instances {
        if instance.shouldDispose(in: root) {
          instance.dispose()
          continue
        }
        keptInstances.append(instance)
        keptBound.append(instance.root.id)
      }
      instances = keptInstances
      bound = keptBound
      var keptOpened: [ComboboxInstance] = []
      keptOpened.reserveCapacity(ComboboxInstance.opened.count)
      for opened in ComboboxInstance.opened {
        if opened.shouldDispose(in: root) {
          opened.dispose()
        } else {
          keptOpened.append(opened)
        }
      }
      ComboboxInstance.opened = keptOpened
    }

    fileprivate static func handleFormReset(_ form: DOM.Element) {
      prune()
      for instance in instances where instance.isConnected && instance.isOwned(by: form) {
        instance.handleFormReset()
      }
    }

    /// Every combobox inside `root` not bound yet (disabled and template rows skipped).
    public static func hydrate(in root: DOM.Element?) {
      prune()
      guard let root else { return }
      for element in root.querySelectorAll(".combobox-view[data-combobox='true']:not([data-disabled='true'])") {
        if element.closest("[data-item-template]") != nil { continue }
        hydrate(element: element)
      }
    }

    public static func hydrate(element: DOM.Element) {
      prune()
      if bound.contains(element.id) { return }
      guard let instance = ComboboxInstance(root: element) else { return }
      bound.append(element.id)
      instances.append(instance)
    }
  }
#endif
