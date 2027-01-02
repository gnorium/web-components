import CSSBuilder
import CSSOMBuilder
import DesignTokens
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Tracks query ownership and request generation for remote-backed DropdownView
/// searches so stale options from an earlier query or failed fetch can never be
/// highlighted or selected via click or keyboard.
struct DropdownRemoteSearchState {
  private(set) var sequence: Int = 0
  private(set) var activeQuery: String = ""
  private(set) var resultsQuery: String? = nil
  private(set) var resultsSequence: Int = -1

  /// Synchronously starts a new query (or returns to own options when empty),
  /// invalidating any prior rendered remote result set immediately before debounce.
  mutating func begin(query: String) -> Int {
    sequence += 1
    activeQuery = query
    resultsQuery = nil
    resultsSequence = -1
    return sequence
  }

  /// Accepts a remote response only when its generation and query match the live input.
  mutating func accept(query: String, sequence answerSequence: Int, liveQuery: String) -> Bool {
    guard answerSequence == sequence,
      !stringIsEmpty(query),
      stringEquals(query, liveQuery),
      stringEquals(query, activeQuery)
    else {
      return false
    }
    resultsQuery = query
    resultsSequence = answerSequence
    return true
  }

  /// Records failure for the current generation and ensures no stale remote result set stays active.
  mutating func fail(sequence answerSequence: Int) -> Bool {
    guard answerSequence == sequence else { return false }
    resultsQuery = nil
    resultsSequence = -1
    return true
  }

  /// Whether the active remote result set is fresh for `liveQuery`.
  func matchesRemoteResults(_ liveQuery: String) -> Bool {
    guard !stringIsEmpty(liveQuery), resultsSequence == sequence else { return false }
    if case .some(let rq) = resultsQuery {
      return stringEquals(rq, liveQuery)
    }
    return false
  }

  /// Whether a remote option tagged with `(optionQuery, optionSequence)` is selectable for `liveQuery`.
  func canSelectRemoteResult(liveQuery: String, optionQuery: String?, optionSequence: Int?) -> Bool {
    guard matchesRemoteResults(liveQuery) else { return false }
    guard case .some(let oq) = optionQuery, stringEquals(oq, liveQuery) else { return false }
    guard let os = optionSequence, os == sequence else { return false }
    return true
  }

  /// Whether own (initial) options are selectable when no remote query is active.
  func canSelectOwnOption(liveQuery: String) -> Bool {
    stringIsEmpty(liveQuery) && stringIsEmpty(activeQuery) && resultsSequence == -1
  }
}

/// Pure WASM-safe helper for updating space-separated `aria-describedby` token
/// lists on required `DropdownView` triggers without clobbering unrelated IDs.
public enum DropdownValidationARIA {
  public static func updatingDescribedBy(
    _ existing: String?,
    token: String,
    include: Bool
  ) -> String? {
    let normalizedToken = stringTrim(token)
    var tokens: [String] = []
    var hasToken = false
    if case .some(let raw) = existing {
      for part in stringSplit(raw, separator: " ") {
        let trimmed = stringTrim(part)
        guard !stringIsEmpty(trimmed) else { continue }
        if !stringIsEmpty(normalizedToken) && stringEquals(trimmed, normalizedToken) {
          if include && !hasToken {
            tokens.append(normalizedToken)
            hasToken = true
          }
          continue
        }
        if !tokens.contains(where: { stringEquals($0, trimmed) }) {
          tokens.append(trimmed)
        }
      }
    }
    if include && !hasToken && !stringIsEmpty(normalizedToken) {
      tokens.append(normalizedToken)
    }
    return tokens.isEmpty ? nil : stringJoin(tokens, separator: " ")
  }
}

// DropdownView is available in both SERVER and CLIENT so DropdownFactory can render +
// hydrate it dynamically (no hand-built replicas). Build() must stay embedded-safe:
// use stringIsEmpty()/stringEquals() instead of String.isEmpty / String.==.
public struct DropdownView: HTMLContent {
  public struct DropdownOption: Sendable {
    public let value: String
    /// What the option belongs to, drawn before `display` as a breadcrumb
    /// is, with BreadcrumbView's chevron between: "English › computer"
    /// (BreadcrumbLabelView). The closed dropdown shows it the same way.
    public let context: String?
    /// Multiple leading context segments joined by `BreadcrumbSeparatorView`
    /// chevrons (e.g. `["Biblio-records", "English"]`). Overrides `context`
    /// when non-empty.
    public let contextSegments: [String]
    public let display: String
    public let altDisplay: String?
    /// Optional record/node kind prefix shown on row 2 separated by a middle
    /// dot (`Biblio-record · Play`, `Lexico-record · Article`, `Node`), keeping
    /// `context`/`contextSegments` strictly for `Language`.
    public let kind: String
    /// Structured second-row segments joined by `BreadcrumbSeparatorView`
    /// chevrons (e.g. `["Play", "William Shakespeare", "2"]` from
    /// `RecordLabelView.metas`). Overrides `altDisplay` when non-empty.
    public let metaSegments: [String]
    /// Lowercase form of display, for mid-sentence use (e.g. tooltip text). Pre-computed server-side to avoid WASI string ops.
    public let displayLower: String?
    /// Its level in a grouped list: 0 a group's head (itself a choice, the
    /// broad one), 1 an option under the head before it, drawn indented.
    /// Nil in a list that is not grouped.
    public let depth: Int?
    /// Its number in a tree, drawn before `display` as a tree row's is
    /// (mono, subtle, a "." after it): "1.2. a fine word" (user,
    /// 2026-11-02). The closed dropdown shows it the same way. Nil for an
    /// option with no number.
    public let number: String?
    /// Extra `data-*` attributes attached to the rendered `.dropdown-option`
    /// element (e.g. `("family-hue", "blue")` on language options).
    public let data: [(String, String)]

    public init(
      value: String, kind: String = "", context: String? = nil, contextSegments: [String] = [], display: String,
      altDisplay: String? = nil, metaSegments: [String] = [], displayLower: String? = nil, depth: Int? = nil,
      number: String? = nil, data: [(String, String)] = []
    ) {
      self.value = value
      self.kind = kind
      self.context = context
      self.contextSegments = contextSegments
      self.display = display
      self.altDisplay = altDisplay
      self.metaSegments = metaSegments
      self.displayLower = displayLower
      self.depth = depth
      self.number = number
      self.data = data
    }
  }

  /// An option's number, then its display (`DropdownOption.number`): the
  /// open list's and the closed dropdown's alike. The space is the spacing
  /// on one line (inline flow has no gap); the open list sets them side by
  /// side, its value wrapping beside the number as a tree row's does.
  static func numberedLabel(number: String, display: String) -> DOM.Node {
    span {
      span { number }
        .class("dropdown-option-number")
      " "
      span { display }
        .class("dropdown-numbered-text")
    }
    .class("dropdown-numbered-label")
    .build()
  }

  /// How one option lays out. Named for the shape, not for the one page that
  /// first wanted it: a form field needs the stacked form just as much as a
  /// sidebar does.
  public enum OptionLayout: Sendable {
    /// Display and alt on one line, alt pushed to the far end.
    case inline
    /// Display over alt, two rows—so neither has to be truncated.
    case stacked
  }

  let id: String
  let name: String
  let labelText: String
  /// Visually hidden label rendered when `labelText` is empty so the trigger
  /// and listbox retain a stable accessible name (for example, filter bar
  /// pickers and value selectors).
  let hiddenLabel: String?
  let options: [DropdownOption]
  let placeholder: String
  let selectedValue: String?
  let required: Bool
  let disabled: Bool
  let tooltip: String?
  let `class`: String
  let buttonWeight: ButtonView.ButtonWeight
  let buttonSize: ButtonView.ButtonSize
  /// A navigation control follows another view's position. Choosing the
  /// current item keeps it selected. It is never a value to post.
  let navigation: Bool
  let fullWidth: Bool
  let dropdownWidth: CSS.Length?
  let menuWidth: CSS.Length?
  let textFontSize: CSS.Length
  let contentJustifyContent: CSS.JustifyContent
  let optionLayout: OptionLayout
  let buttonBorderRadius: ButtonView.ButtonRadius
  let submitFormOnChange: Bool
  /// The id of the form its value submits with, when it sits outside that
  /// form.
  let form: String?
  /// Where its search asks for options, when the server holds too many to
  /// send: typing asks `searchURL?q=…` (debounced, a late answer to an
  /// earlier query dropped) and shows the options of the dropdown the
  /// answer holds in place of its own; an empty query shows its own again.
  /// While the latest query's answer is on its way, the open menu shows a
  /// wait under the options it shows, and one that fails says so in the
  /// wait's place, those options kept (`OptionsStatusView`); the next
  /// keystroke, or the next open, asks again. An earlier query's answer,
  /// or its failure, says nothing.
  let searchURL: String?
  /// Where its own list comes from, when the page draws only its chosen
  /// options (every language: user, 2026-11-05): on its first open it asks
  /// `listURL`, once a page however many dropdowns ask the same, and lists
  /// the options of the dropdown the answer holds after its own (those it
  /// holds already left out), the answer's note after them. While it is on
  /// its way, the open menu shows a wait under the options it draws; one
  /// that fails says so in the wait's place (`OptionsStatusView`), and the
  /// next open asks again (user, 2026-11-05).
  let listURL: String?
  /// Whether the label carries the lighter "(optional)" aside after its
  /// text, as LabelView draws it: not part of the label text.
  let optional: Bool
  let optionalFlag: String
  /// What stands after the label's text (and its "(optional)"), before
  /// its tooltip: a record page's reference marks. Not label text.
  let labelMarks: [DOM.Node]
  /// A line at the end of the menu that is not an option: what the list
  /// leaves out ("Showing the first 100.", `PaginationView.perList`). A
  /// remote search's answer brings its own, as does the list `listURL` gives.
  let note: String?
  /// Whether several options may be chosen at once (an origin step's
  /// relations): a click toggles an option and the menu stays open, the
  /// closed dropdown shows the chosen ones' names in the order chosen
  /// ("Translation, Abridgment"), and the value input holds their values
  /// comma-separated. `selectedValues` are the chosen ones then.
  let multiple: Bool
  let selectedValues: [String]
  let clearable: Bool

  public init(
    id: String,
    name: String,
    label: String,
    hiddenLabel: String? = nil,
    optional: Bool = false,
    optionalFlag: String = "(optional)",
    labelMarks: [DOM.Node] = [],
    options: [DropdownOption],
    placeholder: String = "Select an option",
    selectedValue: String? = nil,
    required: Bool = false,
    disabled: Bool = false,
    tooltip: String? = nil,
    class: String = "",
    buttonWeight: ButtonView.ButtonWeight = .`static`,
    buttonSize: ButtonView.ButtonSize = .large,
    fullWidth: Bool = true,
    width: CSS.Length? = nil,
    menuWidth: CSS.Length? = nil,
    fontSize: CSS.Length = fontSizeMedium16,
    contentJustifyContent: CSS.JustifyContent = .spaceBetween,
    optionLayout: OptionLayout = .inline,
    buttonBorderRadius: ButtonView.ButtonRadius = .base,
    submitFormOnChange: Bool = false,
    form: String? = nil,
    searchURL: String? = nil,
    listURL: String? = nil,
    note: String? = nil,
    multiple: Bool = false,
    selectedValues: [String] = [],
    navigation: Bool = false,
    clearable: Bool = true
  ) {
    self.id = id
    self.name = name
    self.labelText = label
    self.hiddenLabel = hiddenLabel
    self.options = options
    self.placeholder = placeholder
    self.selectedValue = selectedValue
    self.required = required
    self.disabled = disabled
    self.tooltip = tooltip
    self.`class` = `class`
    self.buttonWeight = buttonWeight
    self.buttonSize = buttonSize
    self.fullWidth = fullWidth
    self.dropdownWidth = width
    self.menuWidth = menuWidth
    self.textFontSize = fontSize
    self.contentJustifyContent = contentJustifyContent
    self.optionLayout = optionLayout
    self.buttonBorderRadius = buttonBorderRadius
    self.submitFormOnChange = submitFormOnChange
    self.form = form
    self.searchURL = searchURL
    self.listURL = listURL
    self.optional = optional
    self.optionalFlag = optionalFlag
    self.labelMarks = labelMarks
    self.note = note
    self.multiple = multiple
    self.selectedValues = selectedValues
    self.navigation = navigation
    self.clearable = clearable
  }

  /// Whether `value` is chosen: one of `selectedValues` when several may
  /// be, else `selectedValue`.
  private func isChosen(_ value: String) -> Bool {
    if multiple {
      for chosen in selectedValues where stringEquals(chosen, value) { return true }
      return false
    }
    return stringEquals(value, selectedValue ?? "")
  }

  /// The class of one chosen option's item in the trigger of a dropdown
  /// that takes several (`multiple`), its value in `data-selected-value`.
  public static let selectedItemClass = "dropdown-selected-item"

  /// The event a dropdown's root dispatches, bubbling, as its open menu
  /// closes: one that takes several choices is settled then.
  public static let closedEvent = "dropdown-closed"

  /// An option's name as text with its context before it, the trail's
  /// chevron written as text ("Agent › Nicholas Ling (publisher)"): a
  /// trigger's tooltip. Embedded-safe.
  public static func fullName(context: String, display: String) -> String {
    stringIsEmpty(context) ? display : stringJoin([context, " › ", display], separator: "")
  }

  /// Unicode-normalized, case-folded search key matching `ComboboxView.searchKey`.
  public static func searchKey(_ text: String) -> String {
    ComboboxView.searchKey(text)
  }

  /// Whether a local dropdown option matches `query` under Unicode NFC
  /// case-folded substring matching across display, alt-display, context,
  /// and number fields. An empty or whitespace-only query matches all options.
  public static func matches(
    query: String,
    display: String,
    altDisplay: String? = nil,
    context: String? = nil,
    number: String? = nil
  ) -> Bool {
    let foldedNeedle = searchKey(query)
    if stringIsEmpty(foldedNeedle) { return true }
    if stringContains(searchKey(display), foldedNeedle) { return true }
    if let altDisplay {
      let foldedAlt = searchKey(altDisplay)
      if !stringIsEmpty(foldedAlt) && stringContains(foldedAlt, foldedNeedle) { return true }
    }
    if let context {
      let foldedContext = searchKey(context)
      if !stringIsEmpty(foldedContext) && stringContains(foldedContext, foldedNeedle) { return true }
    }
    if let number {
      let foldedNumber = searchKey(number)
      if !stringIsEmpty(foldedNumber) && stringContains(foldedNumber, foldedNeedle) { return true }
    }
    return false
  }

  public func build() -> DOM.Node {
    let hasVisibleLabel = !stringIsEmpty(labelText)
    let resolvedHiddenLabel: String?
    if !hasVisibleLabel, let hidden = hiddenLabel, !stringIsEmpty(hidden) {
      resolvedHiddenLabel = hidden
    } else {
      resolvedHiddenLabel = nil
    }
    let hasHiddenLabel: Bool
    if let _ = resolvedHiddenLabel {
      hasHiddenLabel = true
    } else {
      hasHiddenLabel = false
    }
    let hasLabelElement = hasVisibleLabel || hasHiddenLabel
    let requiredSubject = hasVisibleLabel ? labelText : (resolvedHiddenLabel ?? "A value")
    let requiredMessage = "\(requiredSubject) is required."
    div {
      // Label
      if hasVisibleLabel {
        div {
          label {
            span { labelText }
              .class("dropdown-label-text")

            if optional {
              span { optionalFlag }
                .class("dropdown-optional-flag")
                .data("optional-flag", true)
            }
          }
          .id("\(id)-label")
          .for("\(id)-trigger")
          .class("dropdown-label-control")

          labelMarks

          if let tooltipText = tooltip {
            TooltipView(tooltip: tooltipText, placement: .bottom) {
              IconView(icon: { size in InfoIconView(size: size) }, size: lineHeightSmall22)
            }
          }
        }
        .class("dropdown-label")
      } else if let hiddenText = resolvedHiddenLabel {
        span { hiddenText }
          .id("\(id)-label")
          .class("visually-hidden")
      }

      // Dropdown container
      div {
        // Hidden input to store the selected value
        let hidden = input()
          .type(.hidden)
          .id(id)
          .name(navigation ? "" : name)
          .value(multiple ? stringJoin(selectedValues, separator: ",") : (selectedValue ?? ""))
          .required(required)
          .disabled(disabled)
        if let form { hidden.form(form) } else { hidden }

        // Determine display text - use selected option's display or placeholder
        let selectedOption: DropdownOption? =
          multiple
          ? nil
          : selectedValue.flatMap { value in
            options.first(where: { stringEquals($0.value, value) })
          }
        // Several chosen: their names in the order chosen, each with its
        // context where it has one ("Agent › Nicholas Ling (publisher)").
        var chosenOptions: [DropdownOption] = []
        if multiple {
          for value in selectedValues {
            if let option = options.first(where: { stringEquals($0.value, value) }) { chosenOptions.append(option) }
          }
        }
        let chosenNames = chosenOptions.map { Self.fullName(context: $0.context ?? "", display: $0.display) }
        let displayText =
          multiple
          ? (chosenNames.isEmpty ? placeholder : EnglishList.joined(chosenNames))
          : (selectedOption?.display ?? placeholder)
        // Trigger button
        var triggerButton = ButtonView(
            label: "",
            weight: buttonWeight,
            size: buttonSize,
            disabled: disabled,
            fullWidth: fullWidth,
            class: "dropdown-trigger",
            labelFontWeight: fontWeightNormal,
            contentJustifyContent: contentJustifyContent,
            borderRadius: buttonBorderRadius
          ) {
            span {
              if let option = selectedOption, let context = option.context {
                BreadcrumbLabelView(context: context, text: option.display)
              } else if let option = selectedOption, let number = option.number {
                Self.numberedLabel(number: number, display: option.display)
              } else if !chosenOptions.isEmpty {
                // Several chosen: each its own item, as English joins a list
                // (`EnglishList`), an option with a context its trail.
                for (index, option) in chosenOptions.enumerated() {
                  EnglishList.separator(before: index, of: chosenOptions.count)
                  span {
                    if let context = option.context {
                      BreadcrumbLabelView(context: context, text: option.display)
                    } else {
                      option.display
                    }
                  }
                  .class(Self.selectedItemClass)
                  .data("selected-value", option.value)
                }
              } else {
                displayText
              }
            }
              .id(stringJoin([id, "-value"], separator: ""))
              .class("dropdown-selected-text")
              .data("dropdown-selected-text", true)
            // One line, faded at an edge that hides some of it and
            // scrolling sideways (`edgeFadeView`); the open list shows it
            // whole.
            .data("edge-fade-view", true)
              .data("placeholder", placeholder)
              .data(
                "selected",
                multiple
                  ? !chosenNames.isEmpty
                  : (selectedValue.map { value in options.contains { stringEquals($0.value, value) } } ?? false))
              .data("disabled", disabled)
              .data("stacked", optionLayout == .stacked)
              .title(options.first { stringEquals($0.value, selectedValue ?? "") }?.altDisplay ?? displayText)

            // Animated chevron icon at the box's end, apart from the
            // value's text—no punctuation of it: the line's height, as an
            // accordion's chevron is (user, 2026-11-09).
            AnimatedUpDownChevronView(
              id: "dropdown-\(id)",
              expanded: false,
              size: lineHeightSmall22,
              class: "dropdown-chevron"
            )
          }
          .id("\(id)-trigger")
          .ariaHaspopup("listbox")
          .ariaExpanded(false)
        if !disabled { triggerButton = triggerButton.ariaControls("\(id)-options") }
        div {
          if hasLabelElement {
            triggerButton.ariaLabelledby(stringJoin([id, "-label ", id, "-value"], separator: ""))
          } else {
            triggerButton
          }
        }
        .class("dropdown-trigger-wrapper")
        .data("dropdown-trigger", true)
        .data("dropdown-id", id)

        // Shown by the submit guard when this dropdown is required and empty:
        // a red border alone said something was wrong without saying what.
        // The same message every field draws (FieldValidationMessageView).
        if required {
          div { FieldValidationMessageView(status: .error, message: requiredMessage) }
            .id(stringJoin([id, "-required-message"], separator: ""))
            .class("dropdown-required-message")
            .role(.alert)
        }

        // Dropdown menu: none for a frozen one, which never opens (its
        // trigger is a disabled button) and is most of a revision page's
        // dropdowns; its value is drawn on the trigger above.
        if !disabled {
        div {
          // Search input
          // The site's search box; the menu's own hydration drives it
          // (filtering, arrows, Enter, focus on open, clearing on close).
          // Medium whatever the dropdown's size: 40 tall, its text 16px.
          div {
            SearchInputView(
              size: .medium,
              placeholder: "Search",
              class: "dropdown-search-input",
              standalone: false,
              inputAttributes: [
                ("role", "combobox"),
                ("aria-autocomplete", "list"),
                ("aria-expanded", "false"),
                ("aria-controls", "\(id)-options"),
              ]
            )
          }
          .class("dropdown-search-input-wrapper")
          .data("dropdown-search", true)

          let list = div {
            options.enumerated().map { index, option -> DOM.Node in
              let isSelected = isChosen(option.value)
              var item = div {
                // Several may be chosen: each option's checkbox says whether
                // it is, as a multiselect menu's item does (`MenuItemView`).
                // The hover fill is the selected fill, so without it a
                // toggle under the pointer showed no change at all.
                if multiple {
                  span {
                    span().class("dropdown-option-checkmark").ariaHidden(true)
                  }
                  .class("dropdown-option-checkbox")
                }
                span {
                  if let context = option.context {
                    BreadcrumbLabelView(context: context, text: option.display)
                  } else if let number = option.number {
                    Self.numberedLabel(number: number, display: option.display)
                  } else {
                    option.display
                  }
                }
                  .class("dropdown-option-display-text")
                  .data("stacked", optionLayout == .stacked)
                
                if let alt = option.altDisplay, !stringIsEmpty(alt) {
                  span { alt }
                    .class("dropdown-option-alt-text")
                    .data("stacked", optionLayout == .stacked)
                }
              }
              .id("\(id)-option-\(index)")
              .class(isSelected ? "dropdown-option is-selected" : "dropdown-option")
              .role(.option)
              .ariaSelected(isSelected)
              .data("dropdown-option", true)
              .data("value", option.value)
              .data("display", option.display)
              .data("display-fold", Self.searchKey(option.display))
              item = item
                .data("context", option.context ?? "")
                .data("number", option.number ?? "")
                .data("display-lower", option.displayLower ?? option.display)
                .data("alt-display", option.altDisplay ?? "")
                .data("selected", isSelected)
                .data("stacked", optionLayout == .stacked)
                .data("hidden", false)
                .data("depth", option.depth.map { "\($0)" } ?? "")
              if let alt = option.altDisplay {
                let foldedAlt = Self.searchKey(alt)
                if !stringIsEmpty(foldedAlt) {
                  item = item.data("alt-display-fold", foldedAlt)
                }
              }
              if let ctx = option.context {
                let foldedContext = Self.searchKey(ctx)
                if !stringIsEmpty(foldedContext) {
                  item = item.data("context-fold", foldedContext)
                }
              }
              if let num = option.number {
                let foldedNumber = Self.searchKey(num)
                if !stringIsEmpty(foldedNumber) {
                  item = item.data("number-fold", foldedNumber)
                }
              }
              for (attr, attrVal) in option.data {
                item = item.data(attr, attrVal)
              }
              return item
            }
            if let note {
              div { note }
                .class("dropdown-note")
                .data("dropdown-note", true)
            }
          }
          .id("\(id)-options")
          .class("dropdown-options-list")
          .role(.listbox)
          .ariaLabelledby(hasLabelElement ? "\(id)-label" : "\(id)-trigger")
          .data("dropdown-options-list", true)
          if multiple {
            list.ariaMultiselectable(true)
          } else {
            list
          }

          // Its list or a search on its way from the server, or failed:
          // said under the options it shows (`OptionsStatusView`). A
          // search's answer goes before it, in the place of its own list.
          if !stringIsEmpty(listURL ?? "") || !stringIsEmpty(searchURL ?? "") {
            OptionsStatusView()
          }
        }
        .class("dropdown-menu")
        .data("dropdown-menu", true)
        .data("open", false)
        }
      }
      .class("dropdown-container")
      .data("dropdown-container", true)
      .data("dropdown-disabled", disabled)
    }
    .class(stringIsEmpty(`class`) ? "dropdown-view" : "dropdown-view \(`class`)")
    .data("submit-form-on-change", submitFormOnChange ? "true" : "false")
    .data("full-width", fullWidth ? "true" : "false")
    .data("fixed-width", dropdownWidth != nil ? "true" : "false")
    .data("menu-width", menuWidth != nil ? "custom" : (dropdownWidth != nil ? "beside-fixed-trigger" : "auto"))
    .data("search-url", searchURL ?? "")
    .data("list-url", listURL ?? "")
    .data("multiple", multiple)
    .data("navigation", navigation)
    .data("clearable", clearable ? "true" : "false")
    .style {
      // This dropdown's own sizes, per instance: the shared rules below
      // read them, and are keyed by the data attributes on the root.
      customProperty("--dropdown-font-size", textFontSize.value)
      if let w = dropdownWidth {
        customProperty("--dropdown-width", w.value)
      }
      if let mw = menuWidth {
        customProperty("--dropdown-menu-width", mw.value)
      }

      selector("&") {
        display(.flex)
        flexDirection(.column)
        gap(spacing8)
      }
      selector("&[data-full-width='true']") {
        width(perc(100))
      }
      media(maxWidth(maxWidthBreakpointMobile)) {
        selector("&[data-full-width='false']") {
          width(perc(100)).important()
        }
      }
      descendant(".field-label") {
        display(.flex)
        alignItems(.center)
        gap(spacing8)
        fontSize(`var`("--dropdown-font-size") as CSS.Length)
        fontWeight(600)
        color(colorBase)
        fontFamily(typographyFontSans)
      }
      // One line, held inside the trigger, fading out at its end when it
      // runs past it (`edgeFadeView`): no tap-to-expand, no ellipsis—the
      // open list shows the whole value.
      // A field's text at every size: a large trigger's 18px is a
      // button's, not a field's.
      descendant(".dropdown-selected-text") {
        fontSize(`var`("--dropdown-font-size") as CSS.Length)
        textAlign(.start)
        color(colorPlaceholder)
        minWidth(0)
      }
      edgeFadeView("& .dropdown-selected-text")
      // The text gives way, not the chevron: beside a cut title it was
      // squeezed to a sliver.
      descendant(".dropdown-chevron") {
        flexShrink(0)
      }
      // A value chosen reads in the base color, disabled or not, as every
      // disabled field's value does; none chosen, the placeholder's.
      descendant(".dropdown-selected-text[data-selected='true']") { color(colorBase) }
      // Only when it is narrow. `stacked` describes the OPTIONS; a full-width
      // trigger has room for the whole title and was cutting it to "An
      // Anglo-Saxon Dic...".
      selector("&:not([data-full-width='true']) .dropdown-selected-text[data-stacked='true']") {
        maxWidth(px(160))
      }
      descendant(".dropdown-trigger-wrapper") {
        width(.fitContent)
        display(.flex)
        flex(1)
        justifyContent(.spaceBetween)
      }
      selector("&[data-full-width='true'] .dropdown-trigger-wrapper") {
        width(perc(100))
      }
      // After the full-width rule: a fixed width wins.
      selector("&[data-fixed-width='true'] .dropdown-trigger-wrapper") {
        width(`var`("--dropdown-width") as CSS.Length)
      }
      // Trigger radius comes from ButtonView(borderRadius:)—do not override here
      // (shared .dropdown-view CSS would otherwise force one radius for all instances).
      media(maxWidth(maxWidthBreakpointMobile)) {
        descendant(".dropdown-trigger-wrapper") {
          width(perc(100)).important()
        }
        descendant(".dropdown-container") {
          width(perc(100)).important()
        }
        descendant(".dropdown-menu") {
          width(perc(100)).important()
          insetInlineStart(0).important()
          insetInlineEnd(0).important()
        }
      }
      // Matches LabelView, which every FieldView label uses: a dropdown in a
      // form is a form field and its label has to look like one.
      // A medium trigger is a form FIELD, and a medium button already is
      // one: inset 8 inside its border on every side, on a 22px line, 40.
      // Set by the submit guard when a required dropdown has no value.
      // The field's ring in red: its 1px border and a 1px outline, two
      // pixels in all without the border growing and moving the text.
      selector("&[data-invalid='true'] .dropdown-trigger") {
        borderColor(borderColorRed).important()
        outline(borderWidthBase, .solid, borderColorRed).important()
        outlineOffset(px(0)).important()
      }
      descendant(".dropdown-required-message") { display(.none) }
      selector("&[data-invalid='true'] .dropdown-required-message") {
        display(.block)
      }
      // Semi-bold, matching the field labels beside it. Bold made a dropdown
      // read as a heavier field than the text inputs it sits among.
      // The label and its tooltip in a row, 8px apart, as every field's.
      descendant(".dropdown-label") {
        display(.flex)
        alignItems(.center)
        gap(spacing8)
      }
      descendant(".dropdown-label-control") {
        display(.inlineFlex)
        alignItems(.center)
        gap(spacing8)
      }
      descendant(".visually-hidden") {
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
      descendant(".dropdown-label-text") {
        fontFamily(typographyFontSans)
        fontSize(fontSizeMedium16)
        fontWeight(fontWeightSemiBold)
        color(colorBase)
      }
      // An aside affixed to the label, not label text: LabelView's
      // `.label-optional-flag`.
      descendant(".dropdown-optional-flag") {
        fontFamily(typographyFontSans)
        fontSize(fontSizeMedium16)
        fontWeight(fontWeightNormal)
        color(colorSubtle)
      }
      // Not an option: no hover, no pointer, never chosen. At least a
      // one-line option's height (48), its line centered in it, never left
      // at the top with the spare height below it.
      descendant(".dropdown-note") {
        display(.flex)
        alignItems(.center)
        padding(spacing8)
        minHeight(ButtonView.ButtonSize.large.minSize)
        boxSizing(.borderBox)
        fontFamily(typographyFontSans)
        fontSize(fontSizeMedium16)
        lineHeight(lineHeightSmall22)
        color(colorSubtle)
        cursor(cursorBase)
        position(.relative)
      }
      // Its rule above it drawn over its top edge, not as a border, so the
      // row keeps a one-line option's measure, 48, its text on the options'
      // inset in every list (user, 2026-11-03).
      descendant(".dropdown-note::before") {
        content("\"\"")
        position(.absolute)
        insetBlockStart(0)
        insetInlineStart(0)
        insetInlineEnd(0)
        height(borderWidthBase)
        backgroundColor(borderColorSubtle)
      }
      ButtonView.phoneStepRowCSS(".dropdown-note", ".dropdown-option")
      // Its search box is as tall as the trigger it hangs from: medium, 40,
      // on a phone, not the step below that a lone medium box takes.
      media(maxWidth(maxWidthBreakpointPhoneNarrow)) {
        selector("\(ButtonView.phoneStep) & .dropdown-search-input[data-size='medium']") {
          customProperty("--search-input-padding", ButtonView.ButtonSize.medium.padding.value).important()
        }
        selector(
          "\(ButtonView.phoneStep) & .dropdown-search-input[data-size='medium'] .search-input",
          "\(ButtonView.phoneStep) & .dropdown-search-input[data-size='medium'] .search-input-button"
        ) {
          fontSize(fontSizeMedium16).important()
        }
      }
      descendant(".dropdown-search-input-wrapper") {
        padding(spacing8)
        borderBlockEnd(borderWidthBase, .solid, borderColorSubtle)
      }
      descendant(".dropdown-option") {
        display(.flex)
        alignItems(.center)
        gap(spacing8)
        // A row: 8 on every side of its 22px line, at least the large
        // control's 48 (user, 2026-10-21), as the field it hangs from.
        padding(spacing8)
        minHeight(ButtonView.ButtonSize.large.minSize)
        lineHeight(lineHeightSmall22)
        boxSizing(.borderBox)
        fontSize(`var`("--dropdown-font-size") as CSS.Length)
        color(colorBase)
        backgroundColor(backgroundColorTransparent)
        cursor(cursorBaseHover)
        transition(transitionPropertyBase, transitionDurationBase, transitionTimingFunctionSystem)
        pseudoClass(.hover) {
          backgroundColor(backgroundColorBlue).important()
          color(colorOnSolid).important()
          selector(
            ".dropdown-option-display-text", ".dropdown-option-alt-text", ".breadcrumb-label-context",
            ".breadcrumb-separator-view", ".dropdown-option-number"
          ) {
            color(colorOnSolid).important()
          }
        }
      }
      // In the open list an option wraps to as many lines as it needs: a
      // tap chooses it, nothing is cut or faded. It wraps between words
      // only, and only when the viewport is narrower than it (the menu is
      // as wide as its longest option): "anywhere" broke "transform/ation"
      // in a menu as narrow as its trigger. A word wider than the viewport
      // itself is the one that breaks.
      descendant(".dropdown-option-display-text") {
        flex(1)
        minWidth(0)
        whiteSpace(.normal)
        overflowWrap(.breakWord)
      }
      // A numbered option's number, as a tree row's (`.record-node-number`):
      // sans, subtle, a "." after it; white on a solid blue row as the
      // other secondary texts are.
      descendant(".dropdown-option-number") {
        fontFamily(typographyFontSans)
        fontWeight(fontWeightNormal)
        color(colorSubtle)
      }
      descendant(".dropdown-option-number::after") {
        content("\".\"")
      }
      // In the open list the number stands beside its value, which wraps
      // in a column of its own.
      descendant(".dropdown-option-display-text .dropdown-numbered-label") {
        display(.flex)
        alignItems(.baseline)
        gap(spacing8)
      }
      descendant(".dropdown-option-display-text .dropdown-option-number") {
        flexShrink(0)
      }
      descendant(".dropdown-option-display-text .dropdown-numbered-text") {
        flex(1)
        minWidth(0)
      }
      // A grouped list: each head a choice of its own, set in semibold, its
      // options indented under it.
      descendant(".dropdown-option[data-depth='0'] .dropdown-option-display-text") {
        fontWeight(fontWeightSemiBold)
      }
      descendant(".dropdown-option[data-depth='1']") {
        paddingInlineStart(spacing32)
      }
      // Two lines on the one-line row's inset, 4 apart: 8 + 22 + 4 + 22 + 8
      // = 64, twice the 32 step of the size scale (user, 2026-11-03).
      descendant(".dropdown-option[data-stacked='true']") {
        flexDirection(.column)
        alignItems(.flexStart)
        gap(spacing4)
        padding(spacing8)
      }
      descendant(".dropdown-option[data-hidden='true']") { display(.none) }
      descendant(".dropdown-option[data-excluded='true']") { display(.none) }
      // One chosen: its row filled. Several: each row's checkbox says it.
      selector("&[data-multiple='false'] .dropdown-option[data-selected='true']") {
        backgroundColor(backgroundColorBlue).important()
        color(colorOnSolid).important()
      }
      selector(
        "&[data-multiple='false'] .dropdown-option[data-selected='true'] .dropdown-option-display-text",
        "&[data-multiple='false'] .dropdown-option[data-selected='true'] .dropdown-option-alt-text",
        "&[data-multiple='false'] .dropdown-option[data-selected='true'] .breadcrumb-label-context",
        "&[data-multiple='false'] .dropdown-option[data-selected='true'] .breadcrumb-separator-view",
        "&[data-multiple='false'] .dropdown-option[data-selected='true'] .dropdown-option-number"
      ) {
        color(colorOnSolid).important()
      }
      // A checkbox's box and mark, as CheckboxView's: square (the minimal
      // radius), its border the control's, blue with a white tick when on.
      descendant(".dropdown-option-checkbox") {
        display(.inlineBlock)
        position(.relative)
        width(minSizeInputBinary)
        height(minSizeInputBinary)
        flexShrink(0)
        border(borderWidthBase, .solid, borderColorInputBinary)
        borderRadius(borderRadiusMinimal)
        backgroundColor(backgroundColorBase)
        boxSizing(.borderBox)
      }
      descendant(".dropdown-option[data-selected='true'] .dropdown-option-checkbox") {
        backgroundColor(backgroundColorInputBinaryChecked)
        borderColor(borderColorInputBinaryChecked)
      }
      // On a solid blue row (highlighted or under the pointer) the box
      // inverts using `colorOnSolid` (white in light mode, dark in dark mode):
      // unchecked, a `colorOnSolid` edge on blue; checked, `colorOnSolid` fill
      // with the tick in the row's blue.
      selector(
        "& .dropdown-option[data-highlighted='true'] .dropdown-option-checkbox",
        "& .dropdown-option:hover .dropdown-option-checkbox"
      ) {
        backgroundColor(backgroundColorTransparent)
        borderColor(colorOnSolid)
      }
      selector(
        "& .dropdown-option[data-highlighted='true'][data-selected='true'] .dropdown-option-checkbox",
        "& .dropdown-option[data-selected='true']:hover .dropdown-option-checkbox"
      ) {
        backgroundColor(colorOnSolid)
      }
      selector(
        "& .dropdown-option[data-highlighted='true'] .dropdown-option-checkmark",
        "& .dropdown-option:hover .dropdown-option-checkmark"
      ) {
        borderRightColor(backgroundColorBlue)
        borderBottomColor(backgroundColorBlue)
      }
      descendant(".dropdown-option-checkmark") {
        display(.none)
        position(.absolute)
        top(perc(50))
        left(perc(50))
        width(px(5))
        height(px(10))
        borderRight(px(2), .solid, colorOnSolid)
        borderBottom(px(2), .solid, colorOnSolid)
        transform(translate(perc(-50), perc(-60)), rotate(deg(45)))
      }
      descendant(".dropdown-option[data-selected='true'] .dropdown-option-checkmark") {
        display(.block)
      }
      descendant(".dropdown-option[data-highlighted='true']") {
        backgroundColor(backgroundColorBlue).important()
        color(colorOnSolid).important()
      }
      selector(
        ".dropdown-option[data-highlighted='true'] .dropdown-option-display-text",
        ".dropdown-option[data-highlighted='true'] .dropdown-option-alt-text",
        ".dropdown-option[data-highlighted='true'] .breadcrumb-label-context",
        ".dropdown-option[data-highlighted='true'] .breadcrumb-separator-view",
        ".dropdown-option[data-highlighted='true'] .dropdown-option-number"
      ) {
        color(colorOnSolid).important()
      }
      // Wrapped, not cut: the menu is the one place a long title is read
      // whole—the trigger above it is the one that ellipses.
      descendant(".dropdown-option-display-text[data-stacked='true']") {
        fontWeight(fontWeightSemiBold)
        fontSize(fontSizeMedium16)
        color(colorBase)
        overflowWrap(.breakWord)
        width(perc(100))
      }
      descendant(".dropdown-option-alt-text[data-stacked='true']") {
        fontSize(fontSizeMedium16)
        color(colorSubtle)
        overflowWrap(.breakWord)
        width(perc(100))
      }
      descendant(".dropdown-option-alt-text[data-stacked='false']") {
        marginInlineStart(.auto)
      }
      descendant(".dropdown-options-list") {
        maxHeight(px(300))
        overflowY(.auto)
      }
      descendant(".dropdown-menu") {
        position(.absolute)
        top(perc(100))
        insetInlineStart(0)
        // At least as wide as its longest option on one line (and as its
        // trigger, or 256px beside a fixed-width trigger), never wider than
        // the viewport's page, its gutters aside: the options wrap only
        // when the viewport forces them to.
        width(.maxContent)
        minWidth(perc(100))
        CSS.Property("max-width", "calc(100dvw - 2 * \(spacing16.value))")
        marginBlockStart(spacing4)
        backgroundColor(backgroundColorBase)
        border(borderWidthBase, .solid, borderColorSubtle)
        borderRadius(borderRadiusBase)
        zIndex(zIndexDropdown)
        display(.none)
        overflow(.hidden)
      }
      // Beside a fixed-width trigger: 256px at least, not the trigger's width.
      selector("&[data-menu-width='beside-fixed-trigger'] .dropdown-menu") {
        minWidth(size256)
      }
      selector("&[data-menu-width='custom'] .dropdown-menu") {
        width(`var`("--dropdown-menu-width") as CSS.Length)
        minWidth(0)
      }
      descendant(".dropdown-menu[data-open='true']") {
        display(.block)
      }
      descendant(".dropdown-container") {
        position(.relative)
        pseudoClass(.focusWithin) {
          zIndex(zIndexDropdown).important()
        }
        selector("&.is-open") {
          zIndex(zIndexDropdown).important()
        }
        // Keep both pixels of the field ring while the button is hovered.
        // Plain and quiet ButtonView states normally clear their border.
        descendant(".button-view.dropdown-trigger[data-weight]:focus-visible") {
          borderColor(borderColorBlueFocus).important()
          outline(borderWidthBase, .solid, borderColorBlueFocus).important()
          outlineOffset(px(0)).important()
        }
      }
    }
  }
}

#if CLIENT
  import DesignTokens
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import WebAPIs
  import WebTypes

  private class DropdownInstance: @unchecked Sendable {
    private var container: DOM.Element?
    private var trigger: DOM.Element?
    private var menu: DOM.Element?
    private var searchInput: DOM.Element?
    private var optionsList: DOM.Element?
    private var selectedText: DOM.Element?
    private var hiddenInput: DOM.Element?
    private var chevronInstance: AnimatedUpDownChevronInstance?
    private var isOpen: Bool = false
    /// The options the list shows now: its own, or a search's.
    private var allOptions: [DOM.Element] = []
    /// Its own options: those the page drew, any chosen search option kept
    /// first (`keepChosen`), the list `listURL` gives after them.
    private var ownOptions: [DOM.Element] = []
    /// A remote search's answer, shown in place of its own list.
    private var resultsList: DOM.Element?
    private var resultOptions: [DOM.Element] = []
    /// The search answer's note, after its options.
    private var resultNote: DOM.Element?
    /// Whether a search's answer shows in place of its own list.
    private var showingResults = false
    private var searchURL: String = ""
    /// Where its own list comes from on its first open
    /// (`DropdownView.listURL`); empty once the list is in.
    private var listURL: String = ""
    /// Whether its list is asked for and not yet in.
    private var listAsked = false
    /// Whether its list's last ask failed, until the next open asks again.
    private var listFailed = false
    /// What it says under the options it shows (`OptionsStatusView`): the
    /// wait for, or the failure of, its list or the latest query's answer.
    private var status: DOM.Element?
    /// Its stable node id, which the page names it by
    /// (`DropdownHydration.option`).
    private(set) var rootID: Int32 = 0
    /// Whether several options may be chosen (`DropdownView.multiple`).
    private var multiple = false
    private var navigation = false
    private var clearable = true
    /// Monotonic counter incremented on every manual user selection, clear, or reset
    /// so delayed async restoration never overwrites or toggles off a newer choice.
    private(set) var interactionGeneration: Int = 0
    /// Monotonic sequence for programmatic `setSelection` calls so newer calls supersede older ones.
    private var pendingSelectionSequence: Int = 0
    private var searchTimer: Int32 = 0
    /// Tracks remote query ownership and generation so stale options are never
    /// selectable during debounce, while a fetch is in flight, or after failure.
    private var remoteSearch = DropdownRemoteSearchState()
    /// Whether a query is typed in its search: what it says under the
    /// options is then the search's, not its list's.
    private var hasQuery = false
    /// Whether the latest query's answer is on its way.
    private var searchBusy = false
    /// Whether the latest query's answer failed.
    private var searchFailed = false
    private let dropdownID: String
    private var nextDynamicOptionNumber: Int = 0
    private var placeholder: String = "Select an option"

    private var highlightIndex: Int = -1
    private var labelElement: DOM.Element?
    private var triggerClickListener: Int32 = -1
    private var labelClickListener: Int32 = -1
    private var searchInputListener: Int32 = -1
    private var focusOutListener: Int32 = -1

    private struct ListListeners {
      let list: DOM.Element
      let mousedown: Int32
      let click: Int32
      let mousemove: Int32
      let mouseleave: Int32
    }

    private var listListeners: [ListListeners] = []

    init(container: DOM.Element, dropdownID: String) {
      self.dropdownID = dropdownID
      self.container = container
      self.lifecycle = FilterControlLifecycle(initiallyConnected: container.isConnected)
      trigger = container.querySelector("[data-dropdown-trigger=\"true\"]")
      menu = container.querySelector("[data-dropdown-menu=\"true\"]")
      status = menu?.querySelector(":scope > .options-status-view")
      searchInput = container.querySelector("[data-dropdown-search=\"true\"] .search-input")
      optionsList = container.querySelector("[data-dropdown-options-list=\"true\"]")
      selectedText = container.querySelector("[data-dropdown-selected-text=\"true\"]")

      // Read the real placeholder from its data attribute—not the current
      // button text, which for a preselected dropdown is the selected option's
      // display (so deselecting would wrongly restore that instead of the
      // placeholder).
      placeholder =
        selectedText?.getAttribute("data-placeholder") ?? selectedText?.innerHTML
        ?? "Select an option"

      if let chevronEl = container.querySelector(".animated-up-down-chevron-view") {
        chevronInstance = AnimatedUpDownChevronFactory.from(element: chevronEl)
      }

      // Find hidden input relative to container
      hiddenInput = container.querySelector("input[type=\"hidden\"]")
      if hiddenInput == nil {
        hiddenInput = container.parentElement?.querySelector("input[type=\"hidden\"]")
      }

      // Get all options
      if let optionsList {
        allOptions = Array(optionsList.querySelectorAll("[data-dropdown-option=\"true\"]"))
      }
      ownOptions = allOptions
      let root = container.closest(".dropdown-view")
      rootID = root?.id ?? container.id
      searchURL = root?.getAttribute(data("search-url")) ?? ""
      listURL = root?.getAttribute(data("list-url")) ?? ""
      multiple = stringEquals(root?.getAttribute(data("multiple")) ?? "", "true")
      navigation = stringEquals(root?.getAttribute(data("navigation")) ?? "", "true")
      clearable = !stringEquals(root?.getAttribute(data("clearable")) ?? "", "false")

      showValue()
      bindEvents()
    }

    /// The trigger and the options showing the value input's choice where
    /// the page drew another. A browser that restores a page's form state (a
    /// tab reopened or brought back, a history entry; Firefox on a reload)
    /// puts a hidden input's value back before the page hydrates, as it does
    /// a select's: the field showed the choice the page drew and posted the
    /// one put back, and a kept draft's restore, finding its value already
    /// there, chose nothing (Submit Testament's Carrier, user 2026-11-03). A
    /// value no option of its own has (a search's) is shown once its search
    /// finds it (`option(_:then:)`), one chosen alone; any other leaves it
    /// as drawn.
    private func showValue() {
      let values = chosenValues()
      var drawn: [String] = []
      for option in optionsList?.querySelectorAll("[data-dropdown-option=\"true\"][data-selected=\"true\"]") ?? [] {
        drawn.append(option.getAttribute(data("value")) ?? "")
      }
      guard !stringEquals(stringJoin(drawn, separator: ","), stringJoin(values, separator: ",")) else { return }
      var chosen: [DOM.Element] = []
      for value in values {
        guard let option = ownOptions.first(where: { stringEquals($0.getAttribute(data("value")) ?? "", value) })
        else {
          guard !multiple, !stringIsEmpty(searchURL) || !stringIsEmpty(listURL) else { return }
          let capturedGeneration = self.interactionGeneration
          self.option(value) { [self] found in
            // Still its value once found: a choice made meanwhile stands.
            guard !self.lifecycle.disposed, self.interactionGeneration == capturedGeneration,
              self.isChosen(value)
            else { return }
            self.show([found])
            self.markChosen()
          }
          return
        }
        chosen.append(option)
      }
      show(chosen)
      markChosen()
    }

    /// The option of `value`, as soon as it has one: at once where it lists
    /// it; else, where it searches the server, once its search for `value`
    /// finds the option of exactly that value, kept in its own list, first,
    /// as a chosen search option is (`keepChosen`). A value the search does
    /// not find has none.
    func option(_ value: String, then: @escaping @Sendable (DOM.Element) -> Void) {
      resolveOption(value) { found in
        if let found { then(found) }
      }
    }

    /// Resolves `value` to an option element, always invoking `then` (with `nil`
    /// when missing, failed, or disposed) so async callers settle cleanly.
    func resolveOption(_ value: String, then: @escaping @Sendable (DOM.Element?) -> Void) {
      if let option = listed(value) {
        then(option)
        return
      }
      guard !stringIsEmpty(value) else {
        then(nil)
        return
      }
      if !stringIsEmpty(listURL), stringIsEmpty(searchURL) {
        SharedLists.take(listURL) { [self] answer in
          guard !self.lifecycle.disposed, let answer else {
            then(nil)
            return
          }
          if !stringIsEmpty(self.listURL) {
            self.listURL = ""
            self.adopt(list: answer)
          }
          then(self.listed(value))
        }
        return
      }
      guard !stringIsEmpty(searchURL) else {
        then(nil)
        return
      }
      let url = stringJoin(
        [searchURL, stringContains(searchURL, "?") ? "&q=" : "?q=", encodeURIComponent(value)], separator: "")
      let answer = document.createElement(.div)
      answer.loadFragment(url) { [self] ok in
        defer { answer.forgetIfDetached() }
        guard !self.lifecycle.disposed, ok else {
          then(nil)
          return
        }
        // Listed meanwhile (its list, or a search, came in): that one.
        if let option = self.listed(value) {
          then(option)
          return
        }
        for found in answer.querySelectorAll("[data-dropdown-option=\"true\"]")
        where stringEquals(found.getAttribute(data("value")) ?? "", value) {
          found.setAttribute(data("hidden"), false)
          self.ensureOptionSemantics(found, assignUniqueID: true)
          self.listFirst([found])
          self.markChosen()
          then(found)
          return
        }
        then(nil)
      }
    }

    /// Idempotently applies `values` without simulating `.click()` toggles.
    func setSelection(
      _ values: [String],
      expectedGeneration: Int,
      completion: (@Sendable (Bool) -> Void)?
    ) {
      guard !lifecycle.disposed, interactionGeneration == expectedGeneration else {
        completion?(false)
        return
      }
      pendingSelectionSequence += 1
      let seq = pendingSelectionSequence
      var wanted: [String] = []
      for raw in values {
        guard !stringIsEmpty(raw) else { continue }
        if !wanted.contains(where: { stringEquals($0, raw) }) {
          wanted.append(raw)
        }
        if !multiple { break }
      }
      if wanted.isEmpty {
        applyResolvedSelection(values: [], options: [], completion: completion)
        return
      }
      var missing: [String] = []
      for value in wanted where listed(value) == nil {
        missing.append(value)
      }
      if missing.isEmpty {
        var chosen: [DOM.Element] = []
        for value in wanted {
          if let option = listed(value) { chosen.append(option) }
        }
        applyResolvedSelection(values: wanted, options: chosen, completion: completion)
        return
      }
      final class ResolutionState: @unchecked Sendable {
        var remaining: Int
        var settled: Bool = false
        init(remaining: Int) { self.remaining = remaining }
      }
      let state = ResolutionState(remaining: missing.count)
      let targetValues = wanted
      for value in missing {
        resolveOption(value) { [self] _ in
          guard !state.settled else { return }
          state.remaining -= 1
          if state.remaining > 0 { return }
          state.settled = true
          guard !self.lifecycle.disposed,
            self.interactionGeneration == expectedGeneration,
            seq == self.pendingSelectionSequence
          else {
            completion?(false)
            return
          }
          var resolvedValues: [String] = []
          var resolvedOptions: [DOM.Element] = []
          for wantedValue in targetValues {
            if let option = self.listed(wantedValue) {
              resolvedValues.append(wantedValue)
              resolvedOptions.append(option)
            }
          }
          guard !resolvedValues.isEmpty else {
            completion?(false)
            return
          }
          self.applyResolvedSelection(values: resolvedValues, options: resolvedOptions, completion: completion)
        }
      }
    }

    private func applyResolvedSelection(
      values: [String],
      options: [DOM.Element],
      completion: (@Sendable (Bool) -> Void)?
    ) {
      let nextValue = multiple ? stringJoin(values, separator: ",") : (values.first ?? "")
      let currentValue = (hiddenInput as? HTML.HTMLInputElement)?.value ?? ""
      let changed = !stringEquals(currentValue, nextValue)
      (hiddenInput as? HTML.HTMLInputElement)?.value = nextValue
      setInvalid(false)
      show(options)
      markChosen()
      if changed, let hiddenInput {
        hiddenInput.dispatchEvent(.change)
      }
      completion?(true)
    }

    /// Replaces dynamic own options with `options`, preserving any still-valid selection.
    func reconcileOptions(_ options: [(value: String, display: String)]) {
      guard !lifecycle.disposed, let optionsList else { return }
      let previousValues = chosenValues()
      let ownNote = optionsList.querySelector(":scope > [data-dropdown-note=\"true\"]")
      for old in ownOptions {
        if old.parentElement?.id == optionsList.id {
          optionsList.removeChild(old)
          old.forgetIfDetached()
        }
      }
      var newOptions: [DOM.Element] = []
      var seenValues: [String] = []
      for entry in options {
        if seenValues.contains(where: { stringEquals($0, entry.value) }) { continue }
        seenValues.append(entry.value)
        let option = document.createElement(.div)
        option.setAttribute("class", "dropdown-option")
        option.setAttribute(.role, .option)
        option.setAttribute(data("dropdown-option"), true)
        option.setAttribute(data("value"), entry.value)
        option.setAttribute(data("display"), entry.display)
        option.setAttribute(data("display-fold"), DropdownView.searchKey(entry.display))
        option.setAttribute(data("context"), "")
        option.setAttribute(data("number"), "")
        option.setAttribute(data("display-lower"), entry.display)
        option.setAttribute(data("alt-display"), "")
        option.setAttribute(data("selected"), false)
        option.setAttribute(data("stacked"), false)
        option.setAttribute(data("hidden"), false)
        option.setAttribute(data("depth"), "")
        option.setAttribute("aria-selected", "false")
        if multiple {
          let checkbox = document.createElement(.span)
          checkbox.setAttribute("class", "dropdown-option-checkbox")
          let mark = document.createElement(.span)
          mark.setAttribute("class", "dropdown-option-checkmark")
          mark.setAttribute("aria-hidden", "true")
          checkbox.appendChild(mark)
          option.appendChild(checkbox)
        }
        let displaySpan = document.createElement(.span)
        displaySpan.setAttribute("class", "dropdown-option-display-text")
        displaySpan.setAttribute(data("stacked"), false)
        displaySpan.textContent = entry.display
        option.appendChild(displaySpan)
        ensureOptionSemantics(option, assignUniqueID: true)
        if let ownNote {
          optionsList.insertBefore(option, ownNote)
        } else {
          optionsList.appendChild(option)
        }
        newOptions.append(option)
      }
      ownOptions = newOptions
      var keptValues: [String] = []
      var chosenOptions: [DOM.Element] = []
      for previous in previousValues {
        if let match = newOptions.first(where: { stringEquals($0.getAttribute(data("value")) ?? "", previous) }) {
          keptValues.append(previous)
          chosenOptions.append(match)
        }
      }
      let previousJoined = stringJoin(previousValues, separator: ",")
      let nextJoined = multiple ? stringJoin(keptValues, separator: ",") : (keptValues.first ?? "")
      let selectionChanged = !stringEquals(previousJoined, nextJoined)
      if selectionChanged {
        (hiddenInput as? HTML.HTMLInputElement)?.value = nextJoined
      }
      show(chosenOptions)
      markChosen()
      if !showingResults && !hasQuery {
        clearHighlight()
        allOptions = newOptions
        applyExclusions()
        if stringIsEmpty(searchURL) { filterOptions() }
      }
      clearHighlight()
      if selectionChanged, let hiddenInput {
        hiddenInput.dispatchEvent(.change)
      }
    }

    /// Resets value, displayed text, `.title`, and `aria-selected` atomically.
    func reset() {
      let hadValue = !stringIsEmpty((hiddenInput as? HTML.HTMLInputElement)?.value ?? "")
      interactionGeneration += 1
      pendingSelectionSequence += 1
      if isOpen {
        closeDropdown(restoreFocus: false)
      }
      (hiddenInput as? HTML.HTMLInputElement)?.value = ""
      setInvalid(false)
      show([])
      if let selectedText {
        selectedText.textContent = placeholder
        selectedText.removeAttribute(.title)
        selectedText.setAttribute(data("selected"), false)
        selectedText.scrollLeft = 0
      }
      markChosen()
      clearHighlight()
      if hadValue, let hiddenInput {
        hiddenInput.dispatchEvent(.change)
      }
    }

    /// The option of `value` it shows now or has shown, its own or a
    /// search's.
    private func listed(_ value: String) -> DOM.Element? {
      for option in ownOptions + resultOptions where stringEquals(option.getAttribute(data("value")) ?? "", value) {
        return option
      }
      return nil
    }

    /// The trigger showing the options `chosen`, as the server draws them:
    /// one, its label (an option with a context its breadcrumb label, one
    /// with a number its numbered label); several, their names in the order
    /// chosen; none, the placeholder.
    private func show(_ chosen: [DOM.Element]) {
      if !multiple, let option = chosen.first {
        let display = option.getAttribute(data("display")) ?? ""
        if let label = option.querySelector(".breadcrumb-label-view") ?? option.querySelector(".dropdown-numbered-label") {
          selectedText?.innerHTML = ""
          selectedText?.appendChild(label.cloneNode(deep: true))
        } else if let selectedText {
          selectedText.textContent = display
        }
        // Its tooltip, its alternative name where it has one.
        let alt = option.getAttribute(data("alt-display")) ?? ""
        selectedText?.setAttribute(.title, stringIsEmpty(alt) ? display : alt)
      } else {
        // Several: each chosen its own item, as the server draws them, an
        // option with a context its trail.
        var names: [String] = []
        if let selectedText { selectedText.textContent = chosen.isEmpty ? placeholder : "" }
        for (index, option) in chosen.enumerated() {
          let display = option.getAttribute(data("display")) ?? ""
          names.append(DropdownView.fullName(context: option.getAttribute(data("context")) ?? "", display: display))
          guard let selectedText else { continue }
          let separator = EnglishList.separator(before: index, of: chosen.count)
          if !stringIsEmpty(separator) { selectedText.appendChild(document.createTextNode(separator)) }
          let item = document.createElement(.span)
          item.setAttribute("class", DropdownView.selectedItemClass)
          item.setAttribute(data("selected-value"), option.getAttribute(data("value")) ?? "")
          if let label = option.querySelector(".breadcrumb-label-view") {
            item.appendChild(label.cloneNode(deep: true))
          } else {
            item.appendChild(document.createTextNode(display))
          }
          selectedText.appendChild(item)
        }
        let shown = EnglishList.joined(names)
        if chosen.isEmpty { selectedText?.removeAttribute(.title) } else { selectedText?.setAttribute(.title, shown) }
      }
      selectedText?.setAttribute(data("selected"), !chosen.isEmpty)
      // A new title starts at its beginning, wherever the last was scrolled to.
      selectedText?.scrollLeft = 0
    }

    /// A pager can move outside the menu's destinations. In that case
    /// show the current label without falsely selecting a destination.
    fileprivate func reflect(_ value: String, label: String) {
      guard navigation, let field = hiddenInput as? HTML.HTMLInputElement else { return }
      if !stringEquals(field.value, value) {
        field.value = value
        markChosen()
      }
      if let selectedText, !stringIsEmpty(label), !stringEquals(selectedText.getAttribute(.title) ?? "", label) {
        selectedText.textContent = label
        selectedText.setAttribute(.title, label)
        selectedText.setAttribute(data("selected"), true)
        selectedText.scrollLeft = 0
      }
    }

    /// Ensures an option element carries listbox option ARIA semantics and a
    /// stable unique ID scoped to this dropdown for `aria-activedescendant`.
    private func ensureOptionSemantics(_ option: DOM.Element, assignUniqueID: Bool = false) {
      option.setAttribute(.role, .option)
      let isIn = isChosen(option.getAttribute(data("value")) ?? "")
      option.setAttribute("aria-selected", isIn ? "true" : "false")
      let existingID = option.getAttribute("id") ?? ""
      if assignUniqueID || stringIsEmpty(existingID) {
        nextDynamicOptionNumber += 1
        option.setAttribute(
          "id",
          stringJoin([dropdownID, "-option-dyn-", intToString(nextDynamicOptionNumber)], separator: "")
        )
      }
    }

    private func setActiveListboxID(_ listboxID: String) {
      trigger?.querySelector("button")?.setAttribute("aria-controls", listboxID)
      searchInput?.setAttribute("aria-controls", listboxID)
    }

    /// Keeps `aria-activedescendant` on the focused combobox search input
    /// synchronized with the keyboard/pointer highlighted option.
    private func syncActiveDescendant() {
      if isOpen, highlightIndex >= 0, highlightIndex < allOptions.count {
        let option = allOptions[highlightIndex]
        var optionID = option.getAttribute("id") ?? ""
        if stringIsEmpty(optionID) {
          nextDynamicOptionNumber += 1
          optionID = stringJoin([dropdownID, "-option-dyn-", intToString(nextDynamicOptionNumber)], separator: "")
          option.setAttribute("id", optionID)
        }
        searchInput?.setAttribute("aria-activedescendant", optionID)
      } else {
        searchInput?.removeAttribute("aria-activedescendant")
      }
    }

    /// Every option of a chosen value marked chosen in the menu, its own
    /// or a search's (a value can be both: a listed language a search
    /// found), every other not.
    private func markChosen() {
      for opt in ownOptions + resultOptions {
        let isIn = isChosen(opt.getAttribute(data("value")) ?? "")
        if isIn { _ = opt.classList.add("is-selected") } else { _ = opt.classList.remove("is-selected") }
        opt.setAttribute(data("selected"), isIn)
        opt.setAttribute("aria-selected", isIn ? "true" : "false")
      }
    }

    private var lifecycle: FilterControlLifecycle

    fileprivate var requiredMessageID: String {
      stringJoin([dropdownID, "-required-message"], separator: "")
    }

    fileprivate func triggerButton() -> DOM.Element? {
      trigger?.querySelector("button") ?? trigger
    }

    fileprivate func shouldPrune() -> Bool {
      lifecycle.shouldPrune(isConnected: isConnected)
    }

    fileprivate func isInside(_ target: DOM.Element) -> Bool {
      if rootID == target.id { return true }
      guard let container else { return false }
      return container.id == target.id || target.contains(container)
    }

    fileprivate func shouldDispose(in target: DOM.Element) -> Bool {
      lifecycle.shouldDispose(targetMatches: isInside(target), isConnected: isConnected)
    }

    fileprivate func dispose() {
      guard lifecycle.markDisposed() else { return }
      if searchTimer != 0 {
        clearTimeout(searchTimer)
        searchTimer = 0
      }
      _ = remoteSearch.begin(query: "")
      isOpen = false
      Self.opened.removeAll { $0.number == number }
      menu?.setAttribute(data("open"), false)
      trigger?.querySelector("button")?.setAttribute(.ariaExpanded, "false")
      searchInput?.setAttribute(.ariaExpanded, "false")
      _ = container?.classList.remove("is-open")
      clearHighlight()
      if triggerClickListener >= 0, let trigger {
        trigger.removeEventListener(.click, triggerClickListener)
        triggerClickListener = -1
      }
      if labelClickListener >= 0, let labelElement {
        labelElement.removeEventListener(.click, labelClickListener)
        labelClickListener = -1
      }
      labelElement = nil
      if searchInputListener >= 0, let searchInput {
        searchInput.removeEventListener(.input, searchInputListener)
        searchInputListener = -1
      }
      if focusOutListener >= 0, let container {
        container.removeEventListener("focusout", focusOutListener)
        focusOutListener = -1
      }
      for bound in listListeners {
        if bound.mousedown >= 0 { bound.list.removeEventListener(.mousedown, bound.mousedown) }
        if bound.click >= 0 { bound.list.removeEventListener(.click, bound.click) }
        if bound.mousemove >= 0 { bound.list.removeEventListener(.mousemove, bound.mousemove) }
        if bound.mouseleave >= 0 { bound.list.removeEventListener(.mouseleave, bound.mouseleave) }
      }
      listListeners = []
      container?.removeAttribute("data-dropdown-hydrated")
    }

    fileprivate func isStructurallyIntact(in view: DOM.Element) -> Bool {
      guard !lifecycle.disposed, view.id == rootID,
        let liveContainer = view.querySelector("[data-dropdown-container=\"true\"]"),
        let container, liveContainer.id == container.id,
        !stringEquals(liveContainer.getAttribute(data("dropdown-disabled")) ?? "", "true"),
        let liveTrigger = liveContainer.querySelector("[data-dropdown-trigger=\"true\"]"),
        liveTrigger.id == trigger?.id,
        let liveMenu = liveContainer.querySelector("[data-dropdown-menu=\"true\"]"),
        liveMenu.id == menu?.id,
        let liveSearch = liveContainer.querySelector("[data-dropdown-search=\"true\"] .search-input"),
        liveSearch.id == searchInput?.id,
        let liveList = liveContainer.querySelector("[data-dropdown-options-list=\"true\"]"),
        liveList.id == optionsList?.id,
        let liveSelected = liveContainer.querySelector("[data-dropdown-selected-text=\"true\"]"),
        liveSelected.id == selectedText?.id
      else {
        return false
      }
      let liveHidden = liveContainer.querySelector("input[type=\"hidden\"]")
        ?? liveContainer.parentElement?.querySelector("input[type=\"hidden\"]")
      guard liveHidden?.id == hiddenInput?.id else { return false }
      let liveMultiple = stringEquals(view.getAttribute(data("multiple")) ?? "", "true")
      let liveNavigation = stringEquals(view.getAttribute(data("navigation")) ?? "", "true")
      let liveClearable = !stringEquals(view.getAttribute(data("clearable")) ?? "", "false")
      let liveSearchURL = view.getAttribute(data("search-url")) ?? ""
      let liveListURL = view.getAttribute(data("list-url")) ?? ""
      guard liveMultiple == multiple,
        liveNavigation == navigation,
        liveClearable == clearable,
        stringEquals(liveSearchURL, searchURL),
        stringEquals(liveListURL, listURL)
      else {
        return false
      }
      return true
    }

    private func isResultsListAttached() -> Bool {
      guard let resultsList, let menu else { return false }
      return resultsList.isConnected && resultsList.parentElement?.id == menu.id
    }

    @discardableResult
    private func releaseDetachedResultsList() -> Bool {
      if let existing = resultsList {
        if isResultsListAttached() { return false }
        var keptListeners: [ListListeners] = []
        for bound in listListeners {
          if bound.list.id == existing.id {
            if bound.mousedown >= 0 { bound.list.removeEventListener(.mousedown, bound.mousedown) }
            if bound.click >= 0 { bound.list.removeEventListener(.click, bound.click) }
            if bound.mousemove >= 0 { bound.list.removeEventListener(.mousemove, bound.mousemove) }
            if bound.mouseleave >= 0 { bound.list.removeEventListener(.mouseleave, bound.mouseleave) }
          } else {
            keptListeners.append(bound)
          }
        }
        listListeners = keptListeners
        for old in resultOptions { old.forgetIfDetached() }
        resultNote?.forgetIfDetached()
        existing.forgetIfDetached()
        resultsList = nil
        resultOptions = []
        resultNote = nil
        showingResults = false
        return true
      }
      if showingResults || !resultOptions.isEmpty || resultNote != nil {
        for old in resultOptions { old.forgetIfDetached() }
        resultNote?.forgetIfDetached()
        resultOptions = []
        resultNote = nil
        showingResults = false
        return true
      }
      return false
    }

    /// Reconciles live DOM option mutations (such as SSE morph updates) against
    /// this surviving dropdown instance while preserving valid selections and
    /// open-menu state without duplicating listeners.
    fileprivate func reconcileFromDOM() {
      guard !lifecycle.disposed, let container, let optionsList else { return }
      container.setAttribute(data("dropdown-hydrated"), true)
      status = menu?.querySelector(":scope > .options-status-view")
      if let nextPlaceholder = selectedText?.getAttribute("data-placeholder"), !stringIsEmpty(nextPlaceholder) {
        placeholder = nextPlaceholder
      }
      if let chevronEl = container.querySelector(".animated-up-down-chevron-view") {
        chevronInstance = AnimatedUpDownChevronFactory.from(element: chevronEl)
      }
      let detachedResults = releaseDetachedResultsList()
      if detachedResults {
        if searchTimer != 0 {
          clearTimeout(searchTimer)
          searchTimer = 0
        }
        _ = remoteSearch.begin(query: "")
        searchBusy = false
        searchFailed = false
        optionsList.removeAttribute(.hidden)
        setActiveListboxID(stringJoin([dropdownID, "-options"], separator: ""))
      }
      let freshOptions = Array(optionsList.querySelectorAll("[data-dropdown-option=\"true\"]"))
      for option in freshOptions {
        ensureOptionSemantics(option)
      }
      ownOptions = freshOptions
      if !showingResults && !hasQuery {
        clearHighlight()
        allOptions = ownOptions
      } else if detachedResults {
        clearHighlight()
        allOptions = ownOptions
      }
      let currentValues = chosenValues()
      var resolvedValues: [String] = []
      var resolvedOptions: [DOM.Element] = []
      for value in currentValues {
        if let match = listed(value) {
          resolvedValues.append(value)
          resolvedOptions.append(match)
        }
      }
      let localOnly = stringIsEmpty(searchURL) && stringIsEmpty(listURL)
      if localOnly {
        if resolvedValues.count != currentValues.count {
          if resolvedValues.isEmpty {
            for option in ownOptions where stringEquals(option.getAttribute(data("selected")) ?? "", "true") {
              let value = option.getAttribute(data("value")) ?? ""
              if !stringIsEmpty(value) {
                resolvedValues.append(value)
                resolvedOptions.append(option)
                if !multiple { break }
              }
            }
          }
          let nextValue = multiple ? stringJoin(resolvedValues, separator: ",") : (resolvedValues.first ?? "")
          (hiddenInput as? HTML.HTMLInputElement)?.value = nextValue
        }
        show(resolvedOptions)
      } else if !resolvedOptions.isEmpty {
        show(resolvedOptions)
      }
      markChosen()
      if isOpen {
        menu?.setAttribute(data("open"), true)
        trigger?.querySelector("button")?.setAttribute(.ariaExpanded, "true")
        searchInput?.setAttribute(.ariaExpanded, "true")
        _ = container.classList.add("is-open")
        chevronInstance?.setState(expanded: true, animated: false)
      }
      if !stringIsEmpty(searchURL) && (detachedResults || (hasQuery && !showingResults && !searchBusy)) {
        let liveQuery = ComboboxView.trimWhitespace((searchInput as? HTML.HTMLInputElement)?.value ?? "")
        if isOpen && !stringIsEmpty(liveQuery) {
          searchRemotely(liveQuery)
          return
        }
        hasQuery = false
        showOwnOptions()
        showStatus()
        return
      }
      if !showingResults && !hasQuery {
        applyExclusions()
        if stringIsEmpty(searchURL) { filterOptions() }
      }
      clearHighlight()
    }

    /// Synchronizes visual error styling (`data-invalid`) and assistive-tech
    /// error semantics (`aria-invalid` + `aria-describedby`) on the trigger.
    fileprivate func setInvalid(_ invalid: Bool) {
      if let container {
        let mark = container.closest(".dropdown-view") ?? container
        if invalid {
          mark.setAttribute("data-invalid", "true")
        } else {
          mark.removeAttribute("data-invalid")
        }
      }
      if let button = triggerButton() {
        if invalid {
          button.setAttribute("aria-invalid", "true")
        } else {
          button.removeAttribute("aria-invalid")
        }
        let updated = DropdownValidationARIA.updatingDescribedBy(
          button.getAttribute("aria-describedby"),
          token: requiredMessageID,
          include: invalid
        )
        if case .some(let value) = updated {
          button.setAttribute("aria-describedby", value)
        } else {
          button.removeAttribute("aria-describedby")
        }
      }
    }

    /// Restores a lost single-select hidden value from the option currently
    /// marked chosen before synthetic or user-initiated submission reads it.
    fileprivate func restoreSelectedHiddenValueIfNeeded(for form: DOM.Element) {
      guard isConnected,
        let field = hiddenInput as? HTML.HTMLInputElement,
        field.hasAttribute("required"),
        FieldValidationHydration.owner(of: field)?.id == form.id
      else { return }
      if stringIsEmpty(field.value), !multiple {
        for option in ownOptions + resultOptions
        where stringEquals(option.getAttribute(data("selected")) ?? "", "true") {
          field.value = option.getAttribute(data("value")) ?? ""
          break
        }
      }
    }

    /// Validates this required dropdown for `form`, updating its invalid state
    /// and ARIA attributes. Returns `true` when valid or not applicable, and
    /// `false` when visible, required, and empty.
    ///
    /// Server-side guards stay—they are the real protection. This only makes
    /// the failure visible and announced where the reader can fix it.
    fileprivate func validateRequiredForForm(_ form: DOM.Element) -> Bool {
      guard isConnected,
        let field = hiddenInput as? HTML.HTMLInputElement,
        field.hasAttribute("required"),
        FieldValidationHydration.owner(of: field)?.id == form.id,
        let container
      else { return true }
      if !FieldValidationHydration.isEnabled(field) {
        setInvalid(false)
        return true
      }
      // What the menu shows chosen is what posts: a hidden value that
      // lost its choice is put back from the option marked chosen.
      if stringIsEmpty(field.value), !multiple {
        for option in ownOptions + resultOptions
        where stringEquals(option.getAttribute(data("selected")) ?? "", "true") {
          field.value = option.getAttribute(data("value")) ?? ""
          break
        }
      }
      let mark = container.closest(".dropdown-view") ?? container
      // A dropdown the reader cannot see cannot be filled in: the
      // translation chain's language sits required inside a hidden group
      // on every non-translation, and blocked every submit with no
      // visible reason. Hidden means not asked.
      let hidden = mark.getBoundingClientRect().map { $0.height <= 0 } ?? true
      if hidden {
        setInvalid(false)
        return true
      }
      if stringIsEmpty(field.value) {
        setInvalid(true)
        return false
      }
      setInvalid(false)
      return true
    }

    fileprivate func focusInvalidTrigger() {
      if let container {
        let mark = container.closest(".dropdown-view") ?? container
        mark.scrollIntoView()
      }
      triggerButton()?.focus()
    }

    private func bindEvents() {
      guard let trigger, searchInput != nil else { return }

      DropdownHydration.ensureRequiredSubmitValidation()

      // Toggle dropdown on trigger click. A link in the value it shows (a
      // citation's claim, leading to its field) is a link: a click on its
      // words follows it, one anywhere else on the trigger opens the menu.
      triggerClickListener = trigger.addEventListener(.click) { [self] event in
        guard !self.lifecycle.disposed else { return }
        if let target = event.target, let _ = target.closest("a[href]") { return }
        self.toggleDropdown()
      }

      // The label points at the hidden value input, which cannot take the
      // focus: a click on it focuses the trigger and opens nothing, as a
      // native select's label does. One that ends selecting the label's
      // words (to copy them) leaves the focus, and the selection, alone.
      // A link in the label's words (a claimed field's, a citation's
      // Claim) is a link: it leads where it points, the field left alone.
      if let dropdownView = container?.closest(".dropdown-view"),
        let label = dropdownView.querySelector(".dropdown-label-control")
          ?? dropdownView.querySelector(".dropdown-label")
      {
        labelElement = label
        labelClickListener = label.addEventListener(.click) { [self] event in
          guard !self.lifecycle.disposed else { return }
          if let target = event.target, let _ = target.closest("a[href]") { return }
          event.preventDefault()
          if let selection = window.getSelection(), !selection.isCollapsed { return }
          (self.trigger?.querySelector("button") ?? self.trigger)?.focus()
        }
      }

      // `required` on the value input does NOTHING: it is type="hidden", and
      // hidden inputs are barred from constraint validation. The browser
      // submitted a dropdown with nothing chosen and the reader got the
      // server's 400 page instead of an error on the field. So the form is
      // checked here, on the one element that can actually be focused.
      // Search functionality
      searchInputListener = searchInput?.addEventListener(.input) { [self] _ in
        guard !self.lifecycle.disposed else { return }
        self.filterOptions()
      } ?? -1

      // Delegate option click/hover/leave once on the options list instead of
      // binding 2 FFI listeners per option (avoids ~20,000 startup FFI calls on
      // large forms like Revise).
      if let list = optionsList {
        bindList(list)
      }

      // Close when keyboard focus leaves the dropdown container completely.
      if let container {
        focusOutListener = container.addEventListener("focusout") { [self] (event: Event) in
          guard !self.lifecycle.disposed, self.isOpen, let next = event.payload.relatedTarget else { return }
          if !container.contains(next) { self.closeDropdown() }
        }
      }

      // The page's clicks and keys reach an open menu alone, through one
      // listener each for every dropdown (user, 2026-11-17: a form's
      // hundreds of dropdowns each heard every key, an arrow key held
      // ran on long after it was let go).
      Self.listen()
    }

    /// Dropdowns whose menu is open now; at most one in practice.
    fileprivate nonisolated(unsafe) static var opened: [DropdownInstance] = []
    nonisolated(unsafe) private static var listening = false
    nonisolated(unsafe) private static var made = 0
    /// This one's own number, which `opened` knows it by.
    private lazy var number: Int = {
      Self.made += 1
      return Self.made
    }()

    fileprivate var isConnected: Bool { container?.isConnected ?? false }

    private static func listen() {
      guard !listening else { return }
      listening = true
      _ = document.addEventListener(.click) { event in
        for dropdown in opened { dropdown.clicked(event) }
      }
      _ = document.addEventListener(.keydown, { event in
        for dropdown in opened { dropdown.pressed(event) }
      }, capture: true)
    }

    /// A click anywhere while its menu is open: outside it, it closes.
    private func clicked(_ event: Event) {
      guard isOpen, let target = event.target, let container else { return }
      if !container.contains(target) { closeDropdown() }
    }

    /// A key while its menu is open: typing goes to its search, the arrows
    /// move its highlight, Enter chooses, Escape closes, Tab closes and lets
    /// focus move on.
    private func pressed(_ event: Event) {
      guard !event.defaultPrevented, isOpen, let container, container.isConnected,
        !SheetMotion.hasBlockingTopLayerOverlay(above: container)
      else { return }
      if let searchInput, !event.metaKey && !event.ctrlKey && !event.altKey && stringIsAlphanumeric(event.key) {
        searchInput.focus()
      } else if stringEquals(event.key, "Tab") {
        self.closeDropdown()
      } else if stringEquals(event.key, "ArrowDown") {
        event.preventDefault()
        self.moveHighlight(1)
      } else if stringEquals(event.key, "ArrowUp") {
        event.preventDefault()
        self.moveHighlight(-1)
      } else if stringEquals(event.key, "Enter") {
        event.preventDefault()
        self.selectHighlighted()
      } else if stringEquals(event.key, "Escape") {
        // Closed, as a native select's list is, the focus back on the
        // field; a dialog it stands in stays open.
        event.preventDefault()
        event.stopPropagation()
        self.closeDropdown(restoreFocus: true)
      }
    }

    /// Delegated mousedown, click, hover and leave on an option list (the
    /// dropdown's own or its search results list): 4 FFI listeners per list
    /// instead of per option. Preventing default on option mousedown keeps
    /// focus inside the dropdown so a scrollable ancestor (such as a modal's
    /// `.dialog-body`) does not steal focus and close the menu on `focusout`
    /// before `click` fires.
    private func bindList(_ list: DOM.Element) {
      let mousedown = list.addEventListener(.mousedown) { [self] event in
        guard !self.lifecycle.disposed else { return }
        if event.target?.closest("[data-dropdown-option='true']") != nil {
          event.preventDefault()
        }
      }
      let click = list.addEventListener(.click) { [self] event in
        guard !self.lifecycle.disposed,
          let target = event.target, let option = target.closest("[data-dropdown-option='true']")
        else { return }
        self.selectOption(option)
      }
      let mousemove = list.addEventListener(.mousemove) { [self] event in
        guard !self.lifecycle.disposed,
          let target = event.target, let option = target.closest("[data-dropdown-option='true']"),
          self.isOptionSelectable(option),
          let i = self.allOptions.firstIndex(where: { $0.id == option.id }), self.highlightIndex != i
        else { return }
        if self.highlightIndex >= 0, self.highlightIndex < self.allOptions.count {
          self.allOptions[self.highlightIndex].setAttribute(data("highlighted"), false)
        }
        self.highlightIndex = i
        option.setAttribute(data("highlighted"), true)
        self.syncActiveDescendant()
      }
      let mouseleave = list.addEventListener(.mouseleave) { [self] _ in
        guard !self.lifecycle.disposed else { return }
        self.clearHighlight()
      }
      listListeners.append(
        ListListeners(list: list, mousedown: mousedown, click: click, mousemove: mousemove, mouseleave: mouseleave))
    }

    private func toggleDropdown() {
      if isOpen {
        closeDropdown(restoreFocus: true)
      } else {
        openDropdown()
      }
    }

    private func activeOptionsList() -> DOM.Element? {
      showingResults ? (resultsList ?? optionsList) : optionsList
    }

    private func openDropdown() {
      lifecycle.noteConnected(isConnected)
      takeList()
      applyExclusions()
      isOpen = true
      if !Self.opened.contains(where: { $0.number == number }) { Self.opened.append(self) }
      menu?.setAttribute(data("open"), true)
      trigger?.querySelector("button")?.setAttribute(.ariaExpanded, "true")
      searchInput?.setAttribute(.ariaExpanded, "true")
      _ = container?.classList.add("is-open")
      morphChevron()
      clearHighlight()
      // Typing goes to the menu's search at once, not to the field that had
      // the focus before the trigger was clicked; reveal the open menu and
      // search input onscreen while keeping below-field placement.
      searchInput?.focus(DOM.FocusOptions(preventScroll: true))
      if let menu {
        ScrollPort.revealManagedSurface(
          surface: menu,
          scrollable: activeOptionsList(),
          focusTarget: searchInput
        )
      }
    }

    /// What a dropdown's root hears as its open menu closes
    /// (`DropdownView.closedEvent`).
    private func closeDropdown(restoreFocus: Bool = false) {
      let wasOpen = isOpen
      let focusInMenu: Bool = {
        guard let menu, let active = document.activeElement else { return false }
        return menu.contains(active)
      }()
      defer {
        // Said once a menu that was open closes: a dropdown of several
        // choices is settled then, its choices made one at a time before.
        if wasOpen, let root = container?.closest(".dropdown-view") {
          root.dispatchEvent(CustomEvent(type: DropdownView.closedEvent, detail: "", bubbles: true))
        }
      }
      isOpen = false
      Self.opened.removeAll { $0.number == number }
      menu?.setAttribute(data("open"), false)
      ScrollPort.resetManagedSurface(scrollable: optionsList)
      ScrollPort.resetManagedSurface(scrollable: resultsList)
      trigger?.querySelector("button")?.setAttribute(.ariaExpanded, "false")
      searchInput?.setAttribute(.ariaExpanded, "false")
      _ = container?.classList.remove("is-open")
      morphChevron()
      clearHighlight()
      (searchInput as? HTML.HTMLInputElement)?.value = ""
      filterOptions()  // Reset filter
      if restoreFocus && (wasOpen || focusInMenu) {
        (trigger?.querySelector("button") ?? trigger)?.focus(DOM.FocusOptions(preventScroll: true))
      }
    }

    private func morphChevron() {
      chevronInstance?.setState(expanded: isOpen, animated: true)
    }

    /// Reads a pre-folded `data-*-fold` attribute when present and non-empty,
    /// lazily folding the raw attribute via `DropdownView.searchKey` (caching
    /// it on the element) for dynamically injected options lacking pre-folded keys.
    private static func foldedAttribute(
      _ foldedKey: String,
      fallback rawKey: String,
      on option: DOM.Element
    ) -> String {
      if let folded = option.getAttribute(data(foldedKey)), !stringIsEmpty(folded) {
        return folded
      }
      if let raw = option.getAttribute(data(rawKey)) {
        let folded = DropdownView.searchKey(raw)
        if !stringIsEmpty(folded) {
          option.setAttribute(data(foldedKey), folded)
          return folded
        }
      }
      return ""
    }

    private func filterOptions() {
      clearHighlight()
      guard let searchInput else { return }

      let searchValue = (searchInput as? HTML.HTMLInputElement)?.value ?? ""
      if !stringIsEmpty(searchURL) {
        searchRemotely(ComboboxView.trimWhitespace(searchValue))
        return
      }

      let foldedNeedle = DropdownView.searchKey(searchValue)
      let matchAll = stringIsEmpty(foldedNeedle)
      var visibleCount = 0
      for option in allOptions {
        guard option.hasAttribute(data("display")) else {
          option.setAttribute(data("hidden"), true)
          continue
        }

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
              if !stringIsEmpty(contextFold) && stringContains(contextFold, foldedNeedle) {
                matches = true
              } else {
                let numberFold = Self.foldedAttribute("number-fold", fallback: "number", on: option)
                matches = !stringIsEmpty(numberFold) && stringContains(numberFold, foldedNeedle)
              }
            }
          }
        }
        if matches {
          option.setAttribute(data("hidden"), "false")
          visibleCount += 1
        } else {
          option.setAttribute(data("hidden"), "true")
        }
      }
      OptionsStatusView.show(visibleCount == 0 && !allOptions.isEmpty ? .empty : .idle, in: status)
    }

    /// Asks the server for the options matching `query`, shortly: each key
    /// typed restarts the wait, and only the latest query's answer is shown.
    /// Synchronously invalidates prior remote results and selectable options
    /// before the debounce fires so stale choices can never be selected via
    /// click or keyboard, and clears stale results on failure.
    private func searchRemotely(_ query: String) {
      if searchTimer != 0 {
        clearTimeout(searchTimer)
        searchTimer = 0
      }
      let asked = remoteSearch.begin(query: query)
      clearHighlight()
      searchFailed = false
      hasQuery = !stringIsEmpty(query)
      searchBusy = hasQuery
      if !hasQuery {
        showOwnOptions()
        showStatus()
        return
      }
      clearRemoteResults()
      allOptions = []
      setActiveListboxID(stringJoin([dropdownID, "-options"], separator: ""))
      showStatus()
      let url = stringJoin(
        [searchURL, stringContains(searchURL, "?") ? "&q=" : "?q=", encodeURIComponent(query)], separator: "")
      searchTimer = setTimeout(250) { [self] in
        self.searchTimer = 0
        guard !self.lifecycle.disposed, self.isConnected, self.isOpen, asked == self.remoteSearch.sequence else {
          return
        }
        let currentQuery = ComboboxView.trimWhitespace((self.searchInput as? HTML.HTMLInputElement)?.value ?? "")
        guard stringEquals(currentQuery, query) else { return }
        // The answer is a dropdown: loaded aside, its options taken.
        let answer = document.createElement(.div)
        answer.loadFragment(url) { [self] ok in
          defer { answer.forgetIfDetached() }
          guard !self.lifecycle.disposed, self.isConnected, asked == self.remoteSearch.sequence else { return }
          let liveQuery = ComboboxView.trimWhitespace((self.searchInput as? HTML.HTMLInputElement)?.value ?? "")
          if ok {
            guard self.isOpen, self.remoteSearch.accept(query: query, sequence: asked, liveQuery: liveQuery) else {
              return
            }
            self.searchBusy = false
            self.searchFailed = false
            self.showResults(from: answer, query: query, sequence: asked)
            self.showStatus()
            return
          }
          guard self.remoteSearch.fail(sequence: asked) else { return }
          self.searchBusy = false
          self.clearHighlight()
          self.clearRemoteResults()
          self.allOptions = []
          // Why it failed is the bridge's to log.
          self.searchFailed = stringEquals(liveQuery, query)
          self.showStatus()
        }
      }
    }

    private func clearRemoteResults() {
      keepChosen()
      if resultsList != nil && !isResultsListAttached() {
        _ = releaseDetachedResultsList()
        return
      }
      if let resultsList {
        for old in resultOptions {
          if old.parentElement?.id == resultsList.id {
            resultsList.removeChild(old)
          }
          old.forgetIfDetached()
        }
        if let resultNote {
          if resultNote.parentElement?.id == resultsList.id {
            resultsList.removeChild(resultNote)
          }
          resultNote.forgetIfDetached()
        }
        resultsList.removeAttribute(data("results-query"))
        resultsList.removeAttribute(data("results-sequence"))
        resultsList.setAttribute(.hidden, "")
      }
      resultOptions = []
      resultNote = nil
      showingResults = false
    }

    /// Says, under the options it shows, the wait for or the failure of the
    /// answer they wait on (`OptionsStatusView`): the latest query's while
    /// one is typed, its list's otherwise.
    private func showStatus() {
      let state: OptionsStatusView.State
      if hasQuery {
        state = searchFailed ? .failed : (searchBusy ? .busy : .idle)
      } else {
        state = listFailed ? .failed : (listAsked ? .busy : .idle)
      }
      OptionsStatusView.show(state, in: status)
    }

    private func showResults(from answer: DOM.Element, query: String, sequence: Int) {
      clearRemoteResults()
      _ = releaseDetachedResultsList()
      if let menu {
        if status == nil || status?.parentElement?.id != menu.id {
          status = menu.querySelector(":scope > .options-status-view")
        }
      }
      let resultsID = stringJoin([dropdownID, "-results"], separator: "")
      let results: DOM.Element
      if let resultsList, isResultsListAttached() {
        results = resultsList
      } else {
        results = document.createElement(.div)
        results.setAttribute("id", resultsID)
        _ = results.classList.add("dropdown-options-list")
        results.setAttribute(.role, .listbox)
        if multiple { results.setAttribute("aria-multiselectable", "true") }
        if let labelledby = optionsList?.getAttribute("aria-labelledby"), !stringIsEmpty(labelledby) {
          results.setAttribute("aria-labelledby", labelledby)
        }
        results.setAttribute(data("dropdown-results"), true)
        // In its own list's place, before what it says under them.
        if let status, let menu, status.parentElement?.id == menu.id {
          menu.insertBefore(results, status)
        } else {
          menu?.appendChild(results)
        }
        bindList(results)
        resultsList = results
      }
      let seqString = intToString(sequence)
      results.setAttribute(data("results-query"), query)
      results.setAttribute(data("results-sequence"), seqString)
      var options: [DOM.Element] = []
      for option in answer.querySelectorAll("[data-dropdown-option=\"true\"]") {
        let selected = isChosen(option.getAttribute(data("value")) ?? "")
        if selected {
          _ = option.classList.add("is-selected")
        } else {
          _ = option.classList.remove("is-selected")
        }
        option.setAttribute(data("selected"), selected)
        option.setAttribute(data("hidden"), false)
        option.setAttribute(data("results-query"), query)
        option.setAttribute(data("results-sequence"), seqString)
        ensureOptionSemantics(option, assignUniqueID: true)
        results.appendChild(option)
        options.append(option)
      }
      resultOptions = options
      if let note = answer.querySelector("[data-dropdown-note=\"true\"]") {
        results.appendChild(note)
        resultNote = note
      }
      optionsList?.setAttribute(.hidden, "")
      results.removeAttribute(.hidden)
      clearHighlight()
      allOptions = options
      showingResults = true
      setActiveListboxID(resultsID)
      applyExclusions()
    }

    private func showOwnOptions() {
      clearHighlight()
      clearRemoteResults()
      optionsList?.removeAttribute(.hidden)
      allOptions = ownOptions
      showingResults = false
      setActiveListboxID(stringJoin([dropdownID, "-options"], separator: ""))
      applyExclusions()
    }

    /// The chosen options a search found that its own list lacks, moved
    /// into its own list, first (user, 2026-11-05): the next answer
    /// replaces a search's options, and a choice stays in the list—where
    /// what reads it finds it (the origin sentence, its language's name),
    /// and shown before a search.
    private func keepChosen() {
      var kept: [DOM.Element] = []
      var found: [DOM.Element] = []
      for option in resultOptions {
        let value = option.getAttribute(data("value")) ?? ""
        let listed = ownOptions.contains { stringEquals($0.getAttribute(data("value")) ?? "", value) }
        if isChosen(value) && !listed { kept.append(option) } else { found.append(option) }
      }
      guard !kept.isEmpty else { return }
      resultOptions = found
      listFirst(kept)
    }

    /// `options` moved to the head of its own list, before every option it
    /// lists (`ownOptions`).
    private func listFirst(_ options: [DOM.Element]) {
      guard let optionsList else { return }
      let first = ownOptions.first
      for option in options {
        option.setAttribute(data("highlighted"), false)
        if let first, let list = first.parentElement {
          list.insertBefore(option, first)
        } else if let note = optionsList.querySelector(":scope > [data-dropdown-note=\"true\"]") {
          optionsList.insertBefore(option, note)
        } else {
          optionsList.appendChild(option)
        }
      }
      ownOptions = options + ownOptions
      if !showingResults && !hasQuery {
        clearHighlight()
        allOptions = ownOptions
      }
    }

    /// Its own list asked for (`listURL`), on its first open: once a page
    /// for every dropdown that asks the same (`SharedLists`). The wait
    /// shows under its options until the list is in; a failed answer is
    /// said in the wait's place (`OptionsStatusView`; the bridge logs why)
    /// and asked again on the next open, which takes the message away while
    /// it waits; once the list is in it never shows again.
    private func takeList() {
      guard !stringIsEmpty(listURL), !listAsked else { return }
      listAsked = true
      listFailed = false
      showStatus()
      SharedLists.take(listURL) { [self] answer in
        guard !self.lifecycle.disposed, self.isConnected else { return }
        self.listAsked = false
        if let answer {
          self.listURL = ""
          self.adopt(list: answer)
        } else {
          self.listFailed = true
        }
        self.showStatus()
      }
    }

    /// The options of the list `answer` holds, each a copy (every dropdown
    /// asking the same list takes its own), listed after its own—one of a
    /// value it lists already left out—with the answer's note after them,
    /// before any note of its own.
    private func adopt(list answer: DOM.Element) {
      guard let optionsList, optionsList.isConnected else { return }
      let ownNote = optionsList.querySelector(":scope > [data-dropdown-note=\"true\"]")
      var added: [DOM.Element] = []
      for source in answer.querySelectorAll("[data-dropdown-option=\"true\"]") {
        let value = source.getAttribute(data("value")) ?? ""
        if ownOptions.contains(where: { stringEquals($0.getAttribute(data("value")) ?? "", value) }) { continue }
        let option = source.cloneNode(deep: true)
        option.setAttribute(data("hidden"), false)
        ensureOptionSemantics(option, assignUniqueID: true)
        if let ownNote { optionsList.insertBefore(option, ownNote) } else { optionsList.appendChild(option) }
        added.append(option)
      }
      if ownNote == nil, let note = answer.querySelector("[data-dropdown-note=\"true\"]") {
        optionsList.appendChild(note.cloneNode(deep: true))
      }
      ownOptions = ownOptions + added
      markChosen()
      if !showingResults && !hasQuery {
        clearHighlight()
        allOptions = ownOptions
        applyExclusions()
        if stringIsEmpty(searchURL) { filterOptions() }
      }
    }

    /// Marks the options the page withholds: values a page sets on the
    /// root as `data-excluded-values` (comma-separated) while it runs—an
    /// origin step's record, which another step already names. Such an
    /// option, its own or a search's, is neither shown nor reached by the
    /// keyboard; read afresh each time the menu shows.
    private func applyExclusions() {
      let listed = container?.closest(".dropdown-view")?.getAttribute(data("excluded-values")) ?? ""
      let excluded = stringIsEmpty(listed) ? [] : stringSplit(listed, separator: ",")
      for option in allOptions {
        let value = option.getAttribute(data("value")) ?? ""
        var out = false
        for other in excluded where stringEquals(other, value) { out = true }
        option.setAttribute(data("excluded"), out)
      }
    }

    /// The chosen values: the value input's, comma-separated when several
    /// may be chosen.
    private func chosenValues() -> [String] {
      let value = (hiddenInput as? HTML.HTMLInputElement)?.value ?? ""
      if stringIsEmpty(value) { return [] }
      return multiple ? stringSplit(value, separator: ",") : [value]
    }

    private func isChosen(_ value: String) -> Bool {
      if stringIsEmpty(value) { return false }
      for chosen in chosenValues() where stringEquals(chosen, value) { return true }
      return false
    }

    /// Several may be chosen: the option toggled in or out, the names shown
    /// in the order chosen, the menu kept open.
    private func toggleOption(_ option: DOM.Element) {
      guard let value = option.getAttribute(data("value")) else { return }
      var values: [String] = []
      var removed = false
      for chosen in chosenValues() {
        if stringEquals(chosen, value) { removed = true } else { values.append(chosen) }
      }
      if !removed { values.append(value) }
      (hiddenInput as? HTML.HTMLInputElement)?.value = stringJoin(values, separator: ",")
      setInvalid(false)
      var chosen: [DOM.Element] = []
      for value in values {
        for opt in ownOptions + resultOptions where stringEquals(opt.getAttribute(data("value")) ?? "", value) {
          chosen.append(opt)
          break
        }
      }
      show(chosen)
      markChosen()
      if let hiddenInput {
        hiddenInput.dispatchEvent(.change)
      }
    }

    private func isOptionSelectable(_ option: DOM.Element) -> Bool {
      guard option.isConnected else { return false }
      if stringEquals(option.getAttribute(data("excluded")) ?? "", "true")
        || stringEquals(option.getAttribute(data("unoffered")) ?? "", "true")
      {
        return false
      }
      guard !stringIsEmpty(searchURL) else { return true }
      let liveQuery = ComboboxView.trimWhitespace((searchInput as? HTML.HTMLInputElement)?.value ?? "")
      if stringIsEmpty(liveQuery) {
        guard !showingResults, remoteSearch.canSelectOwnOption(liveQuery: liveQuery) else { return false }
        return ownOptions.contains { $0.id == option.id }
      }
      guard showingResults, isResultsListAttached() else { return false }
      guard resultOptions.contains(where: { $0.id == option.id }) else { return false }
      let optionQuery = option.getAttribute(data("results-query"))
      let optionSequence = parseInt(option.getAttribute(data("results-sequence")) ?? "")
      return remoteSearch.canSelectRemoteResult(
        liveQuery: liveQuery, optionQuery: optionQuery, optionSequence: optionSequence)
    }

    private func selectOption(_ option: DOM.Element) {
      guard isOptionSelectable(option) else { return }
      interactionGeneration += 1
      pendingSelectionSequence += 1
      if multiple {
        toggleOption(option)
        return
      }
      guard let value = option.getAttribute(data("value")),
        let _ = option.getAttribute(data("display"))
      else { return }

      let currentVal = (hiddenInput as? HTML.HTMLInputElement)?.value ?? ""
      
      if stringEquals(currentVal, value) {
        if navigation || !clearable {
          closeDropdown(restoreFocus: true)
          return
        }
        // Chosen again: toggled off, required or not (user, 2026-11-18:
        // cleared to choose another; a required one left empty is the
        // submit guard's to flag). One that submits its form on change
        // (a sort) keeps it: it would post empty.
        let submits = stringEquals(
          container?.closest(".dropdown-view")?.getAttribute(data("submit-form-on-change")) ?? "", "true")
        if submits, (hiddenInput as? HTML.HTMLInputElement)?.hasAttribute("required") ?? false {
          closeDropdown(restoreFocus: true)
          return
        }
        clearSelection()
        return
      }

      // Update hidden input
      (hiddenInput as? HTML.HTMLInputElement)?.value = value
      // A choice clears the error the submit guard put there.
      setInvalid(false)

      show([option])
      markChosen()

      // Dispatch change event on hidden input
      if let hiddenInput {
        hiddenInput.dispatchEvent(.change)
      }

      closeDropdown(restoreFocus: true)
      submitOwningFormIfConfigured()
    }

    private func submitOwningFormIfConfigured() {
      guard !lifecycle.disposed,
        let container,
        container.isConnected,
        let hiddenInput,
        hiddenInput.isConnected,
        stringEquals(
          container.closest(".dropdown-view")?.getAttribute(data("submit-form-on-change")) ?? "", "true")
      else { return }
      if let form = FieldValidationHydration.owner(of: hiddenInput) as? HTML.HTMLFormElement,
        form.isConnected
      {
        form.requestSubmit()
      }
    }

    private func clearHighlight() {
      if highlightIndex >= 0, highlightIndex < allOptions.count {
        allOptions[highlightIndex].setAttribute(data("highlighted"), false)
      }
      highlightIndex = -1
      syncActiveDescendant()
    }

    private func moveHighlight(_ delta: Int) {
      if !stringIsEmpty(searchURL) {
        let liveQuery = ComboboxView.trimWhitespace((searchInput as? HTML.HTMLInputElement)?.value ?? "")
        if stringIsEmpty(liveQuery) {
          guard !showingResults, remoteSearch.canSelectOwnOption(liveQuery: liveQuery) else {
            clearHighlight()
            return
          }
        } else {
          guard showingResults, remoteSearch.matchesRemoteResults(liveQuery) else {
            clearHighlight()
            return
          }
        }
      }
      guard allOptions.count > 0 else {
        clearHighlight()
        return
      }
      let previous = highlightIndex
      if previous >= 0, previous < allOptions.count {
        allOptions[previous].setAttribute(data("highlighted"), false)
      }
      var candidate = previous < 0 ? (delta > 0 ? -1 : allOptions.count) : previous
      var steps = 0
      var found = false
      while steps < allOptions.count {
        candidate = ((candidate + delta) % allOptions.count + allOptions.count) % allOptions.count
        steps += 1
        if !stringEquals(allOptions[candidate].getAttribute(data("hidden")) ?? "", "true")
          && isOptionSelectable(allOptions[candidate])
        {
          found = true
          break
        }
      }
      guard found else {
        clearHighlight()
        return
      }
      highlightOption(at: candidate)
    }

    private func highlightOption(at index: Int) {
      if highlightIndex >= 0, highlightIndex < allOptions.count, highlightIndex != index {
        allOptions[highlightIndex].setAttribute(data("highlighted"), false)
      }
      highlightIndex = index
      let option = allOptions[index]
      option.setAttribute(data("highlighted"), true)
      syncActiveDescendant()
      let list = option.parentElement ?? activeOptionsList()
      if let menu {
        ScrollPort.revealManagedSurface(surface: menu, scrollable: list, focusTarget: option)
      } else if let list {
        ScrollPort.reveal(option, in: list)
      }
    }

    private func selectHighlighted() {
      guard highlightIndex >= 0, highlightIndex < allOptions.count else { return }
      selectOption(allOptions[highlightIndex])
    }

    private func clearSelection() {
      (hiddenInput as? HTML.HTMLInputElement)?.value = ""
      show([])
      markChosen()

      if let hiddenInput {
        hiddenInput.dispatchEvent(.change)
      }

      closeDropdown(restoreFocus: true)
      submitOwningFormIfConfigured()
    }
  }

  /// The lists dropdowns take on their first open (`DropdownView.listURL`):
  /// each asked once a page, however many dropdowns take it. The answer is
  /// kept by its URL; a dropdown that asks while it is on its way waits for
  /// it, and one that asks after takes it at once. An answer that failed is
  /// forgotten, and told as nil, so the next open asks again.
  ///
  /// Arrays, not a dictionary: hashing a String in Embedded Swift pulls in
  /// Unicode normalization.
  private enum SharedLists {
    nonisolated(unsafe) static var urls: [String] = []
    /// Each URL's answer, nil while it is on its way.
    nonisolated(unsafe) static var answers: [DOM.Element?] = []
    nonisolated(unsafe) static var waiting: [[@Sendable (DOM.Element?) -> Void]] = []

    static func take(_ url: String, _ then: @escaping @Sendable (DOM.Element?) -> Void) {
      for (index, known) in urls.enumerated() where stringEquals(known, url) {
        if let answer = answers[index] { then(answer) } else { waiting[index].append(then) }
        return
      }
      urls.append(url)
      answers.append(nil)
      waiting.append([then])
      let index = urls.count - 1
      let answer = document.createElement(.div)
      answer.loadFragment(url) { ok in
        let told = waiting[index]
        waiting[index] = []
        if ok {
          answers[index] = answer
        } else {
          // Never matched again: the next ask starts afresh.
          urls[index] = ""
          answer.forgetIfDetached()
        }
        for tell in told { tell(ok ? answer : nil) }
      }
    }
  }

  public class DropdownHydration: @unchecked Sendable {
    public static nonisolated(unsafe) var instance: DropdownHydration?
    /// Authoritative registry of every live hydrated dropdown keyed by root
    /// DOM element ID, shared across all `DropdownHydration` instances,
    /// fragment hydrations, and `DropdownFactory.createElement` calls.
    private static nonisolated(unsafe) var registry: [Int32: DropdownInstance] = [:]

    /// The option of `value` in the dropdown `view` (its `.dropdown-view`),
    /// as soon as it has one: at once where it lists it; else, where it
    /// searches the server, once its search finds it, kept in its own list
    /// (`DropdownInstance.option`). A choice put back—a kept draft, a post
    /// the server turned back—is made through it even where the page does
    /// not list it (every language: `DropdownView.listURL`).
    public static func option(_ value: String, in view: DOM.Element, then: @escaping @Sendable (DOM.Element) -> Void) {
      for option in view.querySelectorAll("[data-dropdown-option=\"true\"]")
      where stringEquals(option.getAttribute(data("value")) ?? "", value) {
        then(option)
        return
      }
      lookupInstance(for: view)?.option(value, then: then)
    }

    public init() {
      hydrateAllDropdowns()
    }

    /// Reflect a position without sending a second change event.
    public static func reflect(_ value: String, label: String, in view: DOM.Element) {
      lookupInstance(for: view)?.reflect(value, label: label)
    }

    private static func lookupInstance(for view: DOM.Element) -> DropdownInstance? {
      prune()
      return registry[view.id]
    }

    /// Monotonic per-dropdown user-interaction generation incremented on every manual user selection/clear.
    public static func interactionGeneration(of view: DOM.Element) -> Int {
      lookupInstance(for: view)?.interactionGeneration ?? 0
    }

    /// Idempotently applies `values` to `view` without simulating `.click()` toggles.
    /// Awaits async list/search option resolution if needed, checks `interactionGeneration == expectedGeneration`
    /// before committing, and invokes `completion(applied)` (`false` if superseded or disposed).
    public static func setSelection(
      _ values: [String],
      in view: DOM.Element,
      expectedGeneration: Int,
      completion: (@Sendable (Bool) -> Void)? = nil
    ) {
      guard let match = lookupInstance(for: view) else {
        completion?(false)
        return
      }
      match.setSelection(values, expectedGeneration: expectedGeneration, completion: completion)
    }

    /// Replaces/merges dynamic option entries in `view`, preserving any still-valid selection.
    public static func reconcileOptions(_ options: [(value: String, display: String)], in view: DOM.Element) {
      lookupInstance(for: view)?.reconcileOptions(options)
    }

    /// Resets selection value, displayed text, `.title`, and `aria-selected` atomically.
    public static func reset(in view: DOM.Element) {
      lookupInstance(for: view)?.reset()
    }

    private init(binding: Bool) {}

    public static func shared() -> DropdownHydration {
      if let instance { return instance }
      let created = DropdownHydration(binding: false)
      instance = created
      return created
    }

    public static func hydrateIfPresent() {
      Self.prune()
      guard document.querySelector(".dropdown-view") != nil else { return }
      if let instance {
        instance.hydrateAllDropdowns()
      } else {
        instance = DropdownHydration()
      }
    }

    private static nonisolated(unsafe) var submitValidationBound = false

    /// Registers one coordinated document-level `.submit` listener that
    /// validates every required dropdown owned by the submitted form in DOM
    /// order, marking all visible empty required dropdowns invalid and
    /// focusing only the first invalid trigger once.
    fileprivate static func ensureRequiredSubmitValidation() {
      guard !submitValidationBound else { return }
      submitValidationBound = true
      _ = document.addEventListener(
        .submit,
        { event in
          guard let form = event.target, stringEquals(form.tagName, "FORM") else { return }
          Self.prune()
          guard !registry.isEmpty else { return }

          let orderedViews: [DOM.Element]
          if let formID = form.getAttribute("id"),
            !stringIsEmpty(formID),
            document.querySelector("input[type=\"hidden\"][form]") != nil
          {
            orderedViews = document.querySelectorAll(".dropdown-view")
          } else {
            orderedViews = form.querySelectorAll(".dropdown-view")
          }

          var orderedInstances: [DropdownInstance] = []
          for view in orderedViews {
            if let dropdown = registry[view.id] {
              orderedInstances.append(dropdown)
            }
          }

          for dropdown in orderedInstances {
            dropdown.restoreSelectedHiddenValueIfNeeded(for: form)
          }

          // Only a submit the reader made is checked. The page dispatches one
          // itself only to have the form's lists and statements written out
          // (a draft carried to an amendment, the outline's work form), and
          // marking an empty dropdown red there flashed on the way out.
          guard event.isTrusted, !event.defaultPrevented else { return }

          var firstInvalid: DropdownInstance?
          for dropdown in orderedInstances {
            if !dropdown.validateRequiredForForm(form), firstInvalid == nil {
              firstInvalid = dropdown
            }
          }

          if let first = firstInvalid {
            event.preventDefault()
            event.stopPropagation()
            first.focusInvalidTrigger()
          }
        },
        capture: true)
    }

    private static func pruneList(_ list: [DropdownInstance]) -> [DropdownInstance] {
      var kept: [DropdownInstance] = []
      kept.reserveCapacity(list.count)
      for dropdown in list {
        if dropdown.shouldPrune() {
          dropdown.dispose()
        } else {
          kept.append(dropdown)
        }
      }
      return kept
    }

    private static func disposeMatching(in list: [DropdownInstance], root: DOM.Element) -> [DropdownInstance] {
      var kept: [DropdownInstance] = []
      kept.reserveCapacity(list.count)
      for dropdown in list {
        if dropdown.shouldDispose(in: root) {
          dropdown.dispose()
        } else {
          kept.append(dropdown)
        }
      }
      return kept
    }

    private static func prune() {
      var staleIDs: [Int32] = []
      for (id, dropdown) in registry where dropdown.shouldPrune() {
        staleIDs.append(id)
      }
      for id in staleIDs {
        if let dropdown = registry.removeValue(forKey: id) {
          dropdown.dispose()
        }
      }
      DropdownInstance.opened = pruneList(DropdownInstance.opened)
    }

    /// Disposes any dropdown instances at or inside `root` (and prunes already
    /// disconnected instances) before `root` is removed from the DOM.
    public static func dispose(in root: DOM.Element) {
      var disposeIDs: [Int32] = []
      for (id, dropdown) in registry where dropdown.shouldDispose(in: root) {
        disposeIDs.append(id)
      }
      for id in disposeIDs {
        if let dropdown = registry.removeValue(forKey: id) {
          dropdown.dispose()
        }
      }
      DropdownInstance.opened = disposeMatching(in: DropdownInstance.opened, root: root)
    }

    private static func register(container: DOM.Element, dropdownID: String) {
      let rootID = (container.closest(".dropdown-view") ?? container).id
      guard rootID >= 0 else { return }
      if let existing = registry[rootID] {
        if existing.shouldPrune() {
          registry[rootID] = nil
          existing.dispose()
        } else {
          container.setAttribute(data("dropdown-hydrated"), true)
          return
        }
      }
      let created = DropdownInstance(container: container, dropdownID: dropdownID)
      registry[created.rootID] = created
      container.setAttribute(data("dropdown-hydrated"), true)
    }

    /// Reconciles every `.dropdown-view` at or inside `root` after in-place DOM
    /// morphing (such as live SSE updates): refreshes surviving instances whose
    /// option lists changed, disposes structurally replaced or newly disabled
    /// instances cleanly, and hydrates newly mounted or re-enabled dropdowns.
    public static func reconcile(in root: DOM.Element) {
      prune()
      var views: [DOM.Element] = []
      if root.classList.contains("dropdown-view") {
        views.append(root)
      }
      for view in root.querySelectorAll(".dropdown-view") {
        views.append(view)
      }
      for view in views {
        if view.closest("[data-item-template]") != nil { continue }
        if let existing = lookupInstance(for: view) {
          if existing.isStructurallyIntact(in: view) {
            existing.reconcileFromDOM()
          } else {
            dispose(in: view)
          }
        }
      }
      hydrate(in: root)
    }

    /// The dropdowns a fragment brought in after the page was hydrated, and
    /// only those: every dropdown inside `root`, which must be new to the
    /// page.
    public static func hydrate(in root: DOM.Element) {
      prune()
      var containers: [DOM.Element] = []
      if stringEquals(root.getAttribute(data("dropdown-container")) ?? "", "true"),
        !stringEquals(root.getAttribute(data("dropdown-disabled")) ?? "", "true")
      {
        containers.append(root)
      }
      for container in root.querySelectorAll("[data-dropdown-container=\"true\"]:not([data-dropdown-disabled=\"true\"])") {
        containers.append(container)
      }
      for container in containers {
        if container.closest("[data-item-template]") != nil { continue }
        let rootID = (container.closest(".dropdown-view") ?? container).id
        if registry[rootID] != nil {
          container.setAttribute(data("dropdown-hydrated"), true)
          continue
        }
        guard let trigger = container.querySelector("[data-dropdown-trigger=\"true\"]"),
          let dropdownID = trigger.getAttribute("data-dropdown-id")
        else { continue }
        register(container: container, dropdownID: dropdownID)
      }
    }

    private func hydrateAllDropdowns() {
      Self.prune()
      let allContainers = document.querySelectorAll("[data-dropdown-container=\"true\"]:not([data-dropdown-disabled=\"true\"])")
      for container in allContainers {
        if container.closest("[data-item-template]") != nil { continue }
        let rootID = (container.closest(".dropdown-view") ?? container).id
        if Self.registry[rootID] != nil {
          container.setAttribute(data("dropdown-hydrated"), true)
          continue
        }

        guard let trigger = container.querySelector("[data-dropdown-trigger=\"true\"]"),
          let dropdownID = trigger.getAttribute("data-dropdown-id")
        else { continue }

        Self.register(container: container, dropdownID: dropdownID)
      }
    }

    public func hydrate(element: DOM.Element) {
      let container =
        element.hasAttribute("data-dropdown-container")
        ? element
        : (element.querySelector("[data-dropdown-container=\"true\"]") ?? element)
      guard !stringEquals(container.getAttribute(data("dropdown-disabled")) ?? "", "true") else { return }
      Self.prune()
      let rootID = (container.closest(".dropdown-view") ?? container).id
      if Self.registry[rootID] != nil {
        container.setAttribute(data("dropdown-hydrated"), true)
        return
      }

      guard let trigger = container.querySelector("[data-dropdown-trigger=\"true\"]"),
        let dropdownID = trigger.getAttribute("data-dropdown-id")
      else { return }

      Self.register(container: container, dropdownID: dropdownID)
    }

    public func hydrateDropdown(dropdownID: String) {
      Self.prune()
      let allContainers = document.querySelectorAll("[data-dropdown-container=\"true\"]:not([data-dropdown-disabled=\"true\"])")

      for container in allContainers {
        guard let trigger = container.querySelector("[data-dropdown-trigger=\"true\"]"),
          let id = trigger.getAttribute("data-dropdown-id"),
          stringEquals(id, dropdownID)
        else { continue }

        Self.register(container: container, dropdownID: dropdownID)
        break
      }
    }
  }

  /// CLIENT factory for creating a real `DropdownView` element dynamically (e.g. inside the
  /// translation chain) instead of hand-building a dropdown replica. Pass a retained
  /// `DropdownHydration` (the page-level one, e.g. the chain's `dropdownHydrator`) so the
  /// created dropdown is hydrated and its instance stays alive.
  public enum DropdownFactory {
    public static func createElement(
      id: String,
      name: String,
      label: String = "",
      hiddenLabel: String? = nil,
      optional: Bool = false,
      options: [DropdownView.DropdownOption],
      placeholder: String = "Select an option",
      selectedValue: String? = nil,
      required: Bool = false,
      tooltip: String? = nil,
      class: String = "",
      buttonSize: ButtonView.ButtonSize = .large,
      fullWidth: Bool = true,
      fontSize: CSS.Length = fontSizeMedium16,
      multiple: Bool = false,
      selectedValues: [String] = [],
      clearable: Bool = true,
      hydrator: DropdownHydration? = nil
    ) -> DOM.Element {
      let view = DropdownView(
        id: id,
        name: name,
        label: label,
        hiddenLabel: hiddenLabel,
        optional: optional,
        options: options,
        placeholder: placeholder,
        selectedValue: selectedValue,
        required: required,
        tooltip: tooltip,
        class: `class`,
        buttonSize: buttonSize,
        fullWidth: fullWidth,
        fontSize: fontSize,
        multiple: multiple,
        selectedValues: selectedValues,
        clearable: clearable
      )
      let element = renderDetachedElement(view.render())
      if let hydrator = hydrator,
        let container = element.querySelector("[data-dropdown-container=\"true\"]")
      {
        hydrator.hydrate(element: container)
      }
      return element
    }
  }
#endif
