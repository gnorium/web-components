import EmbeddedSwiftUtilities

/// Tracks mounted and disposed lifecycle state for dynamically created client
/// controls so passive pruning and explicit subtree disposal behave identically
/// across all six filter control families (`DatePicker`, `Combobox`,
/// `TimeInput`, `NumberRangeInput`, `Dropdown`, `TextInput`).
public struct FilterControlLifecycle: Sendable, Equatable {
  public private(set) var everConnected: Bool
  public private(set) var disposed: Bool = false

  public init(initiallyConnected: Bool) {
    self.everConnected = initiallyConnected
  }

  /// Records that the control has been observed attached to the document.
  public mutating func noteConnected(_ isConnected: Bool) {
    if isConnected {
      everConnected = true
    }
  }

  /// Records current connection state and reports whether passive pruning
  /// should drop this control (already disposed, or previously connected and
  /// now detached).
  public mutating func shouldPrune(isConnected: Bool) -> Bool {
    if disposed { return true }
    if isConnected {
      everConnected = true
      return false
    }
    return everConnected
  }

  /// Reports whether explicit disposal targeting a subtree should dispose this
  /// control (`targetMatches` captures `root.id == target.id || target.contains(root)`).
  public mutating func shouldDispose(targetMatches: Bool, isConnected: Bool) -> Bool {
    if disposed || targetMatches {
      return true
    }
    return shouldPrune(isConnected: isConnected)
  }

  /// Marks this control disposed (idempotent; returns `true` only on the first
  /// transition so callers close popovers and cancel timers once).
  @discardableResult
  public mutating func markDisposed() -> Bool {
    if disposed { return false }
    disposed = true
    return true
  }
}

/// Shared, WASM-safe accessible naming helpers used by both SSR `FilterBarView`
/// and client-hydrated `FilterBarInstance` rows so dynamic filter controls keep
/// stable field identity across row additions and field swaps.
public enum FilterBarAria {
  public static let fieldPickerLabel = "Filter field"

  /// Accessible group name for a filter row scoped to `fieldLabel`.
  public static func rowLabel(for fieldLabel: String) -> String {
    let trimmed = stringTrim(fieldLabel)
    return stringIsEmpty(trimmed) ? "Filter" : stringJoin(["Filter by ", trimmed], separator: "")
  }

  /// Accessible name for a row's remove button scoped to `fieldLabel`.
  public static func removeLabel(for fieldLabel: String) -> String {
    let trimmed = stringTrim(fieldLabel)
    return stringIsEmpty(trimmed) ? "Remove filter" : stringJoin(["Remove ", trimmed, " filter"], separator: "")
  }

  /// Accessible name for a row's value control scoped to `fieldLabel`.
  public static func valueLabel(for fieldLabel: String) -> String {
    let trimmed = stringTrim(fieldLabel)
    return stringIsEmpty(trimmed) ? "Filter value" : trimmed
  }
}

/// Pure WASM-safe exclusion logic preventing nonrepeatable filter fields from
/// being selected twice across rows (`F52`).
public enum FilterBarFieldExclusions {
  /// Returns the deduplicated list of nonrepeatable field keys selected in
  /// rows other than `rowIndex`.
  public static func excludedKeys(
    allRows: [(key: String, repeatable: Bool)],
    forRowAt rowIndex: Int
  ) -> [String] {
    var excluded: [String] = []
    for (index, row) in allRows.enumerated() where index != rowIndex {
      guard !row.repeatable, !stringIsEmpty(row.key) else { continue }
      if !excluded.contains(where: { stringEquals($0, row.key) }) {
        excluded.append(row.key)
      }
    }
    return excluded
  }

  /// Whether `candidateKey` may be chosen in `rowIndex` given `allRowKeys`.
  public static func canSelect(
    key candidateKey: String,
    repeatable: Bool,
    allRowKeys: [String],
    at rowIndex: Int
  ) -> Bool {
    if repeatable || stringIsEmpty(candidateKey) { return true }
    for (index, existing) in allRowKeys.enumerated() where index != rowIndex {
      if stringEquals(existing, candidateKey) { return false }
    }
    return true
  }
}

#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import HTMLBuilder
  import WebTypes

  // MARK: - Schema
  /// Declares the available filterable fields for a page.
  ///
  /// A `repeatable` select or text may fill several rows. Each row submits its own
  /// `name=value`, so the query repeats the parameter; a page reads repeated
  /// values of one field as alternatives (OR) and different fields as
  /// conditions that all hold (AND).
  ///
  /// Two fields may submit one parameter, and a value in force goes to the
  /// first that can hold it.
  ///
  /// A range is one parameter holding both its ends (`2026-10-01..2026-10-08`,
  /// `-7d..`, `09:00..17:00`, `1000..5000`), so it never repeats.
  public enum FilterField: Sendable {
    /// Typed text; `repeatable` lets it fill several rows, alternatives
    /// (two IDs list both objects).
    case text(name: String, label: String, placeholder: String, repeatable: Bool = false)
    case select(
      name: String, label: String, options: [(value: String, label: String)],
      repeatable: Bool = false)
    /// A day, as `yyyy-mm-dd`, picked with the date picker.
    case date(name: String, label: String)
    /// Typed text with suggestions (`ComboboxView`): its own `options` while
    /// nothing is typed, then, as it is typed, the ones `searchURL` answers
    /// (`searchURL?q=…`, debounced, its answer a ComboboxView's options).
    /// A suggestion chosen posts its value; text naming none posts as typed.
    /// For a field whose values are too many to list and often typed: a
    /// records list's Voice names.
    case combobox(
      name: String, label: String, options: [(value: String, label: String)], searchURL: String,
      repeatable: Bool = false)
    /// A range of days (`DateRangeValue`), picked with the date picker's
    /// range: presets beside a calendar.
    case dateRange(name: String, label: String)
    /// A span of the day (`TimeRangeValue`), picked with a time input's
    /// range, in the reader's clock, carried in UTC.
    case timeRange(name: String, label: String)
    /// A range of numbers (`NumberRangeValue`), typed in two number inputs,
    /// Start and End, either left open.
    case numberRange(name: String, label: String)

    /// The parameter the field submits.
    public var name: String {
      switch self {
      case .text(let name, _, _, _): return name
      case .select(let name, _, _, _): return name
      case .combobox(let name, _, _, _, _): return name
      case .date(let name, _): return name
      case .dateRange(let name, _): return name
      case .timeRange(let name, _): return name
      case .numberRange(let name, _): return name
      }
    }

    /// What the field picker names the field by: its parameter, or for a
    /// date its parameter marked as one, so two fields of one parameter are
    /// two choices.
    public var key: String {
      switch self {
      case .date(let name, _): return "\(name):date"
      default: return name
      }
    }

    public var label: String {
      switch self {
      case .text(_, let label, _, _): return label
      case .select(_, let label, _, _): return label
      case .combobox(_, let label, _, _, _): return label
      case .date(_, let label): return label
      case .dateRange(_, let label): return label
      case .timeRange(_, let label): return label
      case .numberRange(_, let label): return label
      }
    }

    public var repeatable: Bool {
      switch self {
      case .date, .dateRange, .timeRange, .numberRange: return false
      case .text(_, _, _, let repeatable): return repeatable
      case .select(_, _, _, let repeatable): return repeatable
      case .combobox(_, _, _, _, let repeatable): return repeatable
      }
    }

    /// Whether its value is typed or picked in an input rather than chosen
    /// from a list.
    public var takesInput: Bool {
      switch self {
      case .text, .combobox, .date, .dateRange, .timeRange, .numberRange: return true
      case .select: return false
      }
    }

    /// Whether a value in force can show in this field: a select holds its
    /// options, a date a day, a text anything.
    public func holds(_ value: String) -> Bool {
      switch self {
      case .text, .combobox: return true
      case .select(_, _, let options, _): return options.contains { $0.value == value }
      case .date:
        let parts = value.split(separator: "-")
        return parts.count == 3 && parts.allSatisfy { Int($0) != nil }
      case .dateRange:
        if let _ = DateRangeValue.parse(value) { return true }
        return false
      case .timeRange:
        if let _ = TimeRangeValue.parse(value) { return true }
        return false
      case .numberRange:
        if let _ = NumberRangeValue.parse(value) { return true }
        return false
      }
    }
  }

  // MARK: - Server view

  /// Smart filter bar: dynamic add/remove filter rows, Apply pinned to row 1
  /// col 4 on desktop and placed last in DOM order, in a `QueryCardView`.
  ///
  /// Layout (CSS grid, display:contents on rows):
  ///   Col 1: field picker  Col 2: value  Col 3: +/–  Col 4: Apply (row 1) or − span
  /// On a phone it stacks into one column, Apply last, matching DOM order.
  public struct FilterBarView: HTMLContent {
    let action: String
    let schema: [FilterField]
    /// The filters in force, one per row, in row order. A repeatable field
    /// may appear more than once.
    let activeFilters: [(name: String, value: String)]
    let hiddenFields: [(name: String, value: String)]
    let `class`: String

    public init(
      action: String,
      schema: [FilterField],
      activeFilters: [(name: String, value: String)] = [],
      hiddenFields: [(name: String, value: String)] = [],
      class: String = ""
    ) {
      self.action = action
      self.schema = schema
      self.activeFilters = activeFilters
      self.hiddenFields = hiddenFields
      self.`class` = `class`
    }

    private var activeRows: [(field: FilterField, value: String)] {
      var rows: [(FilterField, String)] = []
      for filter in activeFilters {
        let fields = schema.filter { $0.name == filter.name }
        if let field = fields.first(where: { $0.holds(filter.value) }) ?? fields.first {
          rows.append((field, filter.value))
        }
      }
      if rows.isEmpty, let first = schema.first {
        rows.append((first, ""))
      }
      return rows
    }

    /// Deterministic per-bar ID prefix derived from `action` and `class` so
    /// a modal `FragmentHostView` (e.g. `ReactorsView`) never collides with a
    /// background page's filter bar IDs.
    private var idPrefix: String {
      var bytes: [UInt8] = []
      for b in "\(action)-\(`class`)".utf8 {
        let ok = (b >= 48 && b <= 57) || (b >= 65 && b <= 90) || (b >= 97 && b <= 122)
        if ok {
          bytes.append(b)
        } else if bytes.last != 45 && !bytes.isEmpty {
          bytes.append(45)
        }
      }
      if bytes.last == 45 { bytes.removeLast() }
      return bytes.isEmpty ? "filter" : "filter-\(String(decoding: bytes, as: UTF8.self))"
    }

    public func build() -> DOM.Node {
      // A text or date field's input is built by the client when the field is
      // picked; the page links only the sheets touched while rendering, so
      // build one here, discarded, or the input arrives unstyled.
      if schema.contains(where: \.takesInput) {
        _ = TextInputView(id: "filter-bar-preload", name: "", value: "", fullWidth: true).build()
      }
      if schema.contains(where: { if case .combobox = $0 { return true } else { return false } }) {
        _ = ComboboxView(id: "filter-bar-combobox-preload", name: "").build()
        // And the wait and failure a server's suggestions say under them.
        _ = OptionsStatusView().build()
      }
      if schema.contains(where: {
        switch $0 {
        case .date, .dateRange: return true
        default: return false
        }
      }) {
        _ = DatePickerView(id: "filter-bar-date-preload", name: "", fullWidth: true, range: true).build()
      }
      if schema.contains(where: { if case .timeRange = $0 { return true } else { return false } }) {
        _ = TimeInputView(id: "filter-bar-time-preload", name: "", range: true).build()
      }
      if schema.contains(where: { if case .numberRange = $0 { return true } else { return false } }) {
        _ = NumberRangeInputView(id: "filter-bar-number-preload", name: "").build()
      }
      let rows = activeRows
      let rowMeta = rows.map { (key: $0.field.key, repeatable: $0.field.repeatable) }
      // Another row can always hold a repeatable field; otherwise one row
      // per field.
      let addExhausted = rows.count >= schema.count && !schema.contains(where: \.repeatable)
      let schemaJSON = buildSchemaJSON()

      return QueryCardView(action: action, class: `class`.isEmpty ? "filter-bar-view" : "filter-bar-view \(`class`)") {
        for hidden in hiddenFields {
          input()
            .type(.hidden)
            .name(hidden.name)
            .value(hidden.value)
        }

        div {
          for (index, row) in rows.enumerated() {
            let excluded = FilterBarFieldExclusions.excludedKeys(allRows: rowMeta, forRowAt: index)
            filterRow(
              field: row.field, value: row.value, index: index, isFirst: index == 0,
              addExhausted: addExhausted, excludedFieldKeys: excluded)
          }
          ButtonView(
            label: "Apply",
            icon: IconView(icon: { s in FunnelIconView(size: s) }, size: ButtonView.ButtonSize.large.labelIconSize),
            buttonColor: .blue,
            weight: .solid,
            size: .large,
            type: .submit,
            class: "filter-bar-apply",
            labelFontWeight: fontWeightSemiBold
          )
        }
        .class("filter-bar-grid")
        .data("schema", schemaJSON)
        .data("action", action)
        .data("id-prefix", idPrefix)
        .style {
          selector("&") {
            display(.grid)
            gridTemplateColumns("160px minmax(0, 1fr) 44px auto")
            gap(spacing8)
            alignItems(.center)
            width(perc(100))
          }
          descendant(".filter-bar-row") { display(.contents) }
          descendant(".filter-bar-row[data-first='false'] .filter-bar-remove-btn") { gridColumn("3 / span 2") }
          descendant(".filter-bar-apply") {
            gridColumn("4")
            gridRow("1")
          }
          // On a phone the bar stacks: each part on its own line at full
          // width—field, value, the + or −—and Apply last, under every
          // filter, matching DOM order without CSS `order` reordering.
          media(maxWidth(maxWidthBreakpointMobile)) {
            selector("&") {
              gridTemplateColumns("minmax(0, 1fr)").important()
            }
            descendant(".filter-bar-row[data-first='false'] .filter-bar-remove-btn") {
              gridColumn("auto").important()
            }
            descendant(".filter-bar-apply") {
              gridColumn("auto").important()
              gridRow("auto").important()
            }
          }
        }
      }
      .build()
    }

    @HTMLBuilder
    private func filterRow(
      field: FilterField, value: String, index: Int, isFirst: Bool, addExhausted: Bool,
      excludedFieldKeys: [String]
    ) -> some HTMLContent {
      div {
        // Col 1: field picker
        fieldPicker(activeField: field, rowIndex: index, excludedFieldKeys: excludedFieldKeys)

        // Col 2: value input
        valueInput(field: field, value: value, rowIndex: index)

        // Col 3: + button (row 0) or − button spanning cols 3+4 (other rows)
        if isFirst {
          ButtonView(
            label: "",
            icon: IconView.addAlone,
            buttonColor: .gray,
            weight: .subtle,
            size: .large,
            disabled: addExhausted,
            type: .button,
            ariaLabel: "Add filter",
            class: "filter-bar-add-btn",
            labelFontWeight: fontWeightSemiBold
          )
        } else {
          ButtonView(
            label: "",
            icon: IconView.subtractAlone,
            buttonColor: .gray,
            weight: .subtle,
            size: .large,
            type: .button,
            ariaLabel: FilterBarAria.removeLabel(for: field.label),
            class: "filter-bar-remove-btn",
            labelFontWeight: fontWeightSemiBold
          )
        }
      }
      .class("filter-bar-row")
      .role(.group)
      .ariaLabel(FilterBarAria.rowLabel(for: field.label))
      .data("row-index", "\(index)")
      .data("first", isFirst)
    }

    private func fieldPicker(activeField: FilterField, rowIndex: Int, excludedFieldKeys: [String]) -> DOM.Node {
      let node = DropdownView(
        id: "\(idPrefix)-field-picker-\(rowIndex)",
        name: "__field_\(rowIndex)",
        label: "",
        hiddenLabel: FilterBarAria.fieldPickerLabel,
        options: schema.map { DropdownView.DropdownOption(value: $0.key, display: $0.label) },
        placeholder: "Field",
        selectedValue: activeField.key,
        class: "filter-bar-field-picker",
        fullWidth: true,
        clearable: false
      ).build()
      if !excludedFieldKeys.isEmpty, let element = node as? DOM.Element {
        element.attributes.append(("data-excluded-values", stringJoin(excludedFieldKeys, separator: ",")))
      }
      return node
    }

    @HTMLBuilder
    private func valueInput(field: FilterField, value: String, rowIndex: Int) -> some HTMLContent {
      switch field {
      case .text(let name, let label, let placeholder, _):
        TextInputView(
          id: "\(idPrefix)-\(name)-\(rowIndex)",
          name: name,
          placeholder: placeholder,
          value: value,
          fullWidth: true,
          class: "filter-bar-value-input",
          ariaLabel: FilterBarAria.valueLabel(for: label)
        )

      case .select(let name, let label, let options, _):
        DropdownView(
          id: "\(idPrefix)-\(name)-\(rowIndex)",
          name: name,
          label: "",
          hiddenLabel: FilterBarAria.valueLabel(for: label),
          options: options.map { DropdownView.DropdownOption(value: $0.value, display: $0.label) },
          placeholder: label,
          selectedValue: stringIsEmpty(value) ? nil : value,
          class: "filter-bar-value-select",
          fullWidth: true
        )

      case .combobox(let name, let label, let options, let searchURL, _):
        let bounded = cappedComboboxOptions(options, fieldName: name)
        ComboboxView(
          id: "\(idPrefix)-\(name)-\(rowIndex)",
          name: name,
          ariaLabel: FilterBarAria.valueLabel(for: label),
          options: bounded.map { ComboboxView.Option(value: $0.value, display: $0.label) },
          selectedValue: value,
          placeholder: label,
          searchURL: searchURL,
          class: "filter-bar-value-input"
        )

      case .date(let name, let label):
        DatePickerView(
          id: "\(idPrefix)-\(name)-\(rowIndex)",
          name: name,
          value: value,
          ariaLabel: FilterBarAria.valueLabel(for: label),
          fullWidth: true,
          class: "filter-bar-value-input"
        )

      // A range's placeholder is its field's label, as a select's is.
      case .dateRange(let name, let label):
        DatePickerView(
          id: "\(idPrefix)-\(name)-\(rowIndex)",
          name: name,
          value: value,
          placeholder: label,
          ariaLabel: FilterBarAria.valueLabel(for: label),
          fullWidth: true,
          class: "filter-bar-value-input",
          range: true
        )

      case .timeRange(let name, let label):
        TimeInputView(
          id: "\(idPrefix)-\(name)-\(rowIndex)",
          name: name,
          value: value,
          placeholder: label,
          range: true,
          ariaLabel: FilterBarAria.valueLabel(for: label),
          fullWidth: true,
          class: "filter-bar-value-input"
        )

      case .numberRange(let name, let label):
        NumberRangeInputView(
          id: "\(idPrefix)-\(name)-\(rowIndex)",
          name: name,
          value: value,
          label: label,
          ariaLabel: FilterBarAria.valueLabel(for: label),
          fullWidth: true,
          class: "filter-bar-value-input"
        )
      }
    }

    /// Caps a combobox's embedded options at `PaginationView.perList` (100)
    /// distinct entries while preserving any explicitly active filter values
    /// for `fieldName` so active rows always display their label without
    /// embedding unbounded option lists in HTML or `data-schema`.
    private func cappedComboboxOptions(
      _ options: [(value: String, label: String)],
      fieldName: String
    ) -> [(value: String, label: String)] {
      let limit = PaginationView.perList
      var shown: [(value: String, label: String)] = []
      var seen: Set<String> = []
      shown.reserveCapacity(min(options.count, limit) + activeFilters.count)
      for option in options {
        guard shown.count < limit else { break }
        if seen.insert(option.value).inserted {
          shown.append(option)
        }
      }
      var missingActive: [String] = []
      for filter in activeFilters where filter.name == fieldName && !filter.value.isEmpty && !seen.contains(filter.value) {
        missingActive.append(filter.value)
      }
      if !missingActive.isEmpty {
        let wanted = Set(missingActive)
        var labelsByValue: [String: String] = [:]
        labelsByValue.reserveCapacity(wanted.count)
        for option in options where wanted.contains(option.value) {
          if labelsByValue[option.value] == nil {
            labelsByValue[option.value] = option.label
          }
        }
        for value in missingActive where seen.insert(value).inserted {
          shown.append((value: value, label: labelsByValue[value] ?? value))
        }
      }
      return shown
    }

    private func buildSchemaJSON() -> String {
      var parts: [String] = []
      for field in schema {
        let key = jsonEscapeString(field.key)
        switch field {
        case .text(let name, let label, let placeholder, let repeatable):
          parts.append(
            "{\"key\":\"\(key)\",\"name\":\"\(jsonEscapeString(name))\",\"label\":\"\(jsonEscapeString(label))\",\"type\":\"text\",\"repeatable\":\"\(repeatable)\",\"placeholder\":\"\(jsonEscapeString(placeholder))\"}"
          )
        case .select(let name, let label, let options, let repeatable):
          let opts = options.map { "{\"\(jsonEscapeString($0.value))\":\"\(jsonEscapeString($0.label))\"}" }
            .joined(separator: ",")
          parts.append(
            "{\"key\":\"\(key)\",\"name\":\"\(jsonEscapeString(name))\",\"label\":\"\(jsonEscapeString(label))\",\"type\":\"select\",\"repeatable\":\"\(repeatable)\",\"options\":[\(opts)]}"
          )
        case .combobox(let name, let label, let options, let searchURL, let repeatable):
          let bounded = cappedComboboxOptions(options, fieldName: name)
          let opts = bounded.map { "{\"\(jsonEscapeString($0.value))\":\"\(jsonEscapeString($0.label))\"}" }
            .joined(separator: ",")
          parts.append(
            "{\"key\":\"\(key)\",\"name\":\"\(jsonEscapeString(name))\",\"label\":\"\(jsonEscapeString(label))\",\"type\":\"combobox\",\"repeatable\":\"\(repeatable)\",\"searchURL\":\"\(jsonEscapeString(searchURL))\",\"options\":[\(opts)]}"
          )
        case .date(let name, let label):
          parts.append(
            "{\"key\":\"\(key)\",\"name\":\"\(jsonEscapeString(name))\",\"label\":\"\(jsonEscapeString(label))\",\"type\":\"date\"}"
          )
        case .dateRange(let name, let label):
          parts.append(
            "{\"key\":\"\(key)\",\"name\":\"\(jsonEscapeString(name))\",\"label\":\"\(jsonEscapeString(label))\",\"type\":\"daterange\"}"
          )
        case .timeRange(let name, let label):
          parts.append(
            "{\"key\":\"\(key)\",\"name\":\"\(jsonEscapeString(name))\",\"label\":\"\(jsonEscapeString(label))\",\"type\":\"timerange\"}"
          )
        case .numberRange(let name, let label):
          parts.append(
            "{\"key\":\"\(key)\",\"name\":\"\(jsonEscapeString(name))\",\"label\":\"\(jsonEscapeString(label))\",\"type\":\"numberrange\"}"
          )
        }
      }
      return "[\(parts.joined(separator: ","))]"
    }
  }
#endif

// MARK: - WASM hydration

#if CLIENT
  import DesignTokens
  import DOMBuilder
  import HTMLBuilder
  import WebAPIs
  import WebTypes

  public class FilterBarHydration: @unchecked Sendable {
    public static nonisolated(unsafe) var instance: FilterBarHydration?
    private let dropdownHydration = DropdownHydration.shared()
    private let textInputHydration = TextInputHydration.shared()
    private let datePickerHydration = DatePickerHydration.shared()
    private let timeInputHydration = TimeInputHydration.shared()
    private let numberRangeInputHydration = NumberRangeInputHydration.shared()

    public static func hydrateIfPresent() {
      guard document.querySelector(".filter-bar-view") != nil else { return }
      instance = FilterBarHydration()
    }

    public init() {
      bind(in: document.body)
    }

    /// The filter bars a fragment brought in after the page was hydrated
    /// (`FragmentHostView`), each bound once.
    public static func hydrate(in root: DOM.Element) {
      if let instance { instance.bind(in: root) } else { instance = FilterBarHydration() }
    }

    /// Disposes every hydrated filter control and portaled tooltip at or inside
    /// `subtree` immediately before removing `subtree` from the DOM.
    public static func disposeControls(in subtree: DOM.Element) {
      TooltipHydration.release(in: subtree)
      DatePickerHydration.dispose(in: subtree)
      ComboboxHydration.dispose(in: subtree)
      TimeInputHydration.dispose(in: subtree)
      NumberRangeInputHydration.dispose(in: subtree)
      DropdownHydration.dispose(in: subtree)
      TextInputHydration.dispose(in: subtree)
    }

    private func bind(in root: DOM.Element) {
      let grids = root.querySelectorAll(".filter-bar-grid")
      for grid in grids {
        if stringEquals(grid.dataset["filterBarHydrated"] ?? "", "true") { continue }
        grid.dataset["filterBarHydrated"] = "true"
        _ = FilterBarInstance(
          grid: grid,
          dropdownHydration: dropdownHydration,
          textInputHydration: textInputHydration,
          datePickerHydration: datePickerHydration,
          timeInputHydration: timeInputHydration,
          numberRangeInputHydration: numberRangeInputHydration
        )
      }
    }
  }

  // WASM-safe schema entry—struct avoids [String:String] dict subscript (String.hashValue culprit)
  private struct SchemaEntry: @unchecked Sendable {
    /// What the field picker names it by; `name` is the parameter it submits.
    let key: String
    let name: String
    let label: String
    let isText: Bool
    let isCombobox: Bool
    /// Where a combobox asks for suggestions.
    let searchURL: String
    let isDate: Bool
    let isDateRange: Bool
    let isTimeRange: Bool
    let isNumberRange: Bool
    let placeholder: String
    let repeatable: Bool
  }

  private class FilterBarInstance: @unchecked Sendable {
    private static nonisolated(unsafe) var uniqueCounter = 0
    private let grid: DOM.Element
    private let dropdownHydration: DropdownHydration
    private let textInputHydration: TextInputHydration
    private let datePickerHydration: DatePickerHydration
    private let timeInputHydration: TimeInputHydration
    private let numberRangeInputHydration: NumberRangeInputHydration
    private var schema: [SchemaEntry] = []
    private var lastValidKeys: [(rowID: Int32, key: String)] = []
    private var revertingPicker = false

    private func nextUniqueID() -> Int {
      Self.uniqueCounter += 1
      return Self.uniqueCounter
    }

    init(
      grid: DOM.Element, dropdownHydration: DropdownHydration, textInputHydration: TextInputHydration,
      datePickerHydration: DatePickerHydration, timeInputHydration: TimeInputHydration,
      numberRangeInputHydration: NumberRangeInputHydration
    ) {
      self.grid = grid
      self.dropdownHydration = dropdownHydration
      self.textInputHydration = textInputHydration
      self.datePickerHydration = datePickerHydration
      self.timeInputHydration = timeInputHydration
      self.numberRangeInputHydration = numberRangeInputHydration
      let existingRows = grid.querySelectorAll(".filter-bar-row").count
      if existingRows > Self.uniqueCounter { Self.uniqueCounter = existingRows }
      parseSchema()
      wireRows()
      syncFieldPickerExclusions()
      wireAddButton()
    }

    // MARK: - Setup

    private func parseSchema() {
      guard let raw = grid.getAttribute(data("schema")), !stringIsEmpty(raw) else { return }
      for obj in jsonArrayElements(raw) {
        guard let key = extractJSONString(obj, key: "key"),
          let name = extractJSONString(obj, key: "name"),
          let typeStr = extractJSONString(obj, key: "type")
        else { continue }
        let label = extractJSONString(obj, key: "label") ?? name
        let placeholder = extractJSONString(obj, key: "placeholder") ?? ""
        let isText = stringEquals(typeStr, "text")
        let isCombobox = stringEquals(typeStr, "combobox")
        let searchURL = extractJSONString(obj, key: "searchURL") ?? ""
        let isDate = stringEquals(typeStr, "date")
        let isDateRange = stringEquals(typeStr, "daterange")
        let isTimeRange = stringEquals(typeStr, "timerange")
        let isNumberRange = stringEquals(typeStr, "numberrange")
        let repeatable = extractJSONString(obj, key: "repeatable").map { stringEquals($0, "true") } ?? false
        schema.append(
          SchemaEntry(
            key: key, name: name, label: label, isText: isText, isCombobox: isCombobox, searchURL: searchURL,
            isDate: isDate, isDateRange: isDateRange,
            isTimeRange: isTimeRange, isNumberRange: isNumberRange, placeholder: placeholder, repeatable: repeatable))
      }
    }

    private func wireRows() {
      let rows = grid.querySelectorAll(".filter-bar-row")
      for row in rows {
        wireFieldPicker(in: row)
        wireRemoveButton(in: row)
      }
    }

    private func wireAddButton() {
      guard let btn = grid.querySelector(".filter-bar-add-btn") else { return }
      _ = btn.addEventListener(.click) { [self] _ in self.addRow() }
      updateAddButton()
    }

    private func updateAddButton() {
      guard let btn = grid.querySelector(".filter-bar-add-btn") else { return }
      let exhausted = nextField() == nil
      if exhausted {
        btn.setAttribute("disabled", "true")
      } else {
        btn.removeAttribute("disabled")
      }
    }

    // MARK: - Field picker

    private func wireFieldPicker(in row: DOM.Element) {
      guard let container = row.querySelector(".filter-bar-field-picker"),
        let hiddenInput = container.querySelector(#"input[type="hidden"]"#) as? HTML.HTMLInputElement
      else { return }
      setLastValidKey(hiddenInput.value, for: row)
      if let entry = schema.first(where: { stringEquals($0.key, hiddenInput.value) }) {
        syncRowAria(row: row, fieldLabel: entry.label)
      }
      _ = hiddenInput.addEventListener(.change) { [self] _ in
        self.onFieldChange(fieldKey: hiddenInput.value, row: row)
      }
    }

    private func onFieldChange(fieldKey: String, row: DOM.Element) {
      guard !revertingPicker else { return }
      if stringIsEmpty(fieldKey) {
        clearValueInputs(in: row)
        setLastValidKey("", for: row)
        syncRowAria(row: row, fieldLabel: "")
        syncFieldPickerExclusions()
        updateAddButton()
        return
      }
      guard let entry = schema.first(where: { stringEquals($0.key, fieldKey) }) else { return }
      let rows = grid.querySelectorAll(".filter-bar-row")
      if let rowIndex = rows.firstIndex(where: { $0.id == row.id }) {
        var allRowKeys: [String] = []
        for otherRow in rows {
          let rawKey =
            (otherRow.querySelector(#".filter-bar-field-picker input[type="hidden"]"#) as? HTML.HTMLInputElement)?
            .value ?? ""
          allRowKeys.append(rawKey)
        }
        if !FilterBarFieldExclusions.canSelect(
          key: fieldKey, repeatable: entry.repeatable, allRowKeys: allRowKeys, at: rowIndex)
        {
          let previousKey = lastValidKey(for: row)
          if let picker = row.querySelector(".filter-bar-field-picker") {
            revertingPicker = true
            let gen = DropdownHydration.interactionGeneration(of: picker)
            DropdownHydration.setSelection(
              stringIsEmpty(previousKey) ? [] : [previousKey],
              in: picker,
              expectedGeneration: gen
            )
            revertingPicker = false
          }
          syncFieldPickerExclusions()
          updateAddButton()
          return
        }
      }
      setLastValidKey(fieldKey, for: row)
      syncRowAria(row: row, fieldLabel: entry.label)
      replaceValueInput(in: row, with: entry, value: "")
      syncFieldPickerExclusions()
      updateAddButton()
    }

    private func lastValidKey(for row: DOM.Element) -> String {
      for entry in lastValidKeys where entry.rowID == row.id {
        return entry.key
      }
      return ""
    }

    private func setLastValidKey(_ key: String, for row: DOM.Element) {
      for index in lastValidKeys.indices where lastValidKeys[index].rowID == row.id {
        lastValidKeys[index].key = key
        return
      }
      lastValidKeys.append((rowID: row.id, key: key))
    }

    private func removeLastValidKey(for row: DOM.Element) {
      lastValidKeys.removeAll { $0.rowID == row.id }
    }

    private func syncFieldPickerExclusions() {
      let rows = grid.querySelectorAll(".filter-bar-row")
      var rowMeta: [(key: String, repeatable: Bool)] = []
      for row in rows {
        let key =
          (row.querySelector(#".filter-bar-field-picker input[type="hidden"]"#) as? HTML.HTMLInputElement)?.value
          ?? ""
        let repeatable = schema.first(where: { stringEquals($0.key, key) })?.repeatable ?? false
        rowMeta.append((key: key, repeatable: repeatable))
      }
      for (index, row) in rows.enumerated() {
        guard let picker = row.querySelector(".filter-bar-field-picker") else { continue }
        let excluded = FilterBarFieldExclusions.excludedKeys(allRows: rowMeta, forRowAt: index)
        if excluded.isEmpty {
          picker.removeAttribute(data("excluded-values"))
        } else {
          picker.setAttribute(data("excluded-values"), stringJoin(excluded, separator: ","))
        }
      }
    }

    private func clearValueInputs(in row: DOM.Element) {
      for existing in row.querySelectorAll(".filter-bar-value-input") {
        disposeControls(in: existing)
        existing.remove()
        existing.forgetIfDetached()
      }
      for existing in row.querySelectorAll(".filter-bar-value-select") {
        disposeControls(in: existing)
        existing.remove()
        existing.forgetIfDetached()
      }
    }

    private func syncRowAria(row: DOM.Element, fieldLabel: String) {
      row.setAttribute(.role, .group)
      row.setAttribute("aria-label", FilterBarAria.rowLabel(for: fieldLabel))
      row.querySelector(".filter-bar-remove-btn")?
        .setAttribute("aria-label", FilterBarAria.removeLabel(for: fieldLabel))
    }

    // MARK: - Value input swap

    private func idPrefix() -> String {
      let raw = grid.getAttribute(data("id-prefix")) ?? ""
      return stringIsEmpty(raw) ? "filter" : raw
    }

    private func disposeControls(in subtree: DOM.Element) {
      FilterBarHydration.disposeControls(in: subtree)
    }

    private func buildValueControl(id: String, entry: SchemaEntry, value: String) -> DOM.Element {
      let valueLabel = FilterBarAria.valueLabel(for: entry.label)
      if entry.isDate || entry.isDateRange {
        return DatePickerFactory.createElement(
          id: id,
          name: entry.name,
          value: value,
          placeholder: entry.isDateRange ? entry.label : "Select a date",
          ariaLabel: valueLabel,
          fullWidth: true,
          class: "filter-bar-value-input",
          range: entry.isDateRange,
          hydrator: nil
        )
      } else if entry.isTimeRange {
        return TimeInputFactory.createElement(
          id: id,
          name: entry.name,
          value: value,
          placeholder: entry.label,
          range: true,
          ariaLabel: valueLabel,
          fullWidth: true,
          class: "filter-bar-value-input",
          hydrator: nil
        )
      } else if entry.isNumberRange {
        return numberRangeInput(id: id, entry: entry, value: value)
      } else if entry.isCombobox {
        return ComboboxFactory.createElement(
          id: id, name: entry.name, label: valueLabel, options: optionsForField(entry.key),
          value: value, searchURL: entry.searchURL, class: "filter-bar-value-input",
          deferHydration: true)
      } else if entry.isText {
        return TextInputFactory.createElement(
          id: id,
          name: entry.name,
          placeholder: entry.placeholder,
          value: value,
          fullWidth: true,
          class: "filter-bar-value-input",
          ariaLabel: valueLabel,
          hydrator: nil
        )
      } else {
        let options = optionsForField(entry.key)
        return DropdownFactory.createElement(
          id: id,
          name: entry.name,
          hiddenLabel: valueLabel,
          options: options,
          placeholder: entry.label,
          selectedValue: stringIsEmpty(value) ? nil : value,
          class: "filter-bar-value-select",
          fullWidth: true,
          hydrator: nil
        )
      }
    }

    private func hydrateValueControl(_ element: DOM.Element, for entry: SchemaEntry) {
      if entry.isDate || entry.isDateRange {
        datePickerHydration.hydrate(element: element)
      } else if entry.isTimeRange {
        timeInputHydration.hydrate(element: element)
      } else if entry.isNumberRange {
        hydrateNumberRangeInput(element)
      } else if entry.isCombobox {
        ComboboxHydration.hydrate(element: element)
      } else if entry.isText {
        textInputHydration.hydrate(element: element)
      } else {
        dropdownHydration.hydrate(element: element)
      }
    }

    private func replaceValueInput(in row: DOM.Element, with entry: SchemaEntry, value: String) {
      let fieldName = entry.name
      let swapID = stringJoin([idPrefix(), "-", fieldName, "-swap-", intToString(nextUniqueID())], separator: "")

      // Dispose and remove existing value input(s) before inserting the replacement.
      clearValueInputs(in: row)

      // Insert before +/– button (col 3), then hydrate while connected so
      // `everConnected` is immediately true on registration.
      let addOrRemoveBtn =
        row.querySelector(".filter-bar-add-btn") ?? row.querySelector(".filter-bar-remove-btn")
      let control = buildValueControl(id: swapID, entry: entry, value: value)
      row.insertBefore(control, addOrRemoveBtn)
      hydrateValueControl(control, for: entry)
      TooltipHydration.hydrate(in: control)
    }

    private func optionsForField(_ fieldKey: String) -> [DropdownView.DropdownOption] {
      guard let rawSchema = grid.getAttribute(data("schema")) else { return [] }
      for fieldObj in jsonArrayElements(rawSchema) {
        guard let key = extractJSONString(fieldObj, key: "key"), stringEquals(key, fieldKey) else { continue }
        for (memberKey, rawOptions) in jsonObjectMembers(fieldObj) where stringEquals(memberKey, "options") {
          var result: [DropdownView.DropdownOption] = []
          for optObj in jsonArrayElements(rawOptions) {
            for (optValue, optLabel) in jsonTopLevelFields(optObj) {
              result.append(DropdownView.DropdownOption(value: optValue, display: optLabel))
            }
          }
          return result
        }
        return []
      }
      return []
    }

    // MARK: - Add / Remove

    private func addRow() {
      guard let nextField = nextField() else { return }

      let built = buildNewRow(field: nextField, rowIndex: nextRowIndex())
      let row = built.row
      if let applyBtn = grid.querySelector(":scope > .filter-bar-apply") {
        grid.insertBefore(row, applyBtn)
      } else {
        grid.appendChild(row)
      }
      dropdownHydration.hydrate(element: built.picker)
      hydrateValueControl(built.valueControl, for: nextField)
      TooltipHydration.hydrate(in: row)
      wireFieldPicker(in: row)
      wireRemoveButton(in: row)
      syncFieldPickerExclusions()
      updateAddButton()
      (row.querySelector(".filter-bar-field-picker .dropdown-trigger")
        ?? row.querySelector(".filter-bar-field-picker button"))?.focus()
    }

    private func wireRemoveButton(in row: DOM.Element) {
      guard let btn = row.querySelector(".filter-bar-remove-btn") else { return }
      _ = btn.addEventListener(.click) { [self] _ in self.removeRow(row) }
    }

    private func removeRow(_ row: DOM.Element) {
      let rows = grid.querySelectorAll(".filter-bar-row")
      let rowIndex = rows.firstIndex(where: { $0.id == row.id })
      let hadFocus = document.activeElement.map { $0.closest(".filter-bar-row")?.id == row.id } ?? false
      var fallbackFocus: DOM.Element?
      if let index = rowIndex {
        if index + 1 < rows.count {
          fallbackFocus = rows[index + 1].querySelector(".filter-bar-remove-btn")
        }
        if fallbackFocus == nil && index > 0 {
          fallbackFocus =
            rows[index - 1].querySelector(".filter-bar-remove-btn")
            ?? rows[index - 1].querySelector(".filter-bar-add-btn")
        }
      }
      disposeControls(in: row)
      removeLastValidKey(for: row)
      row.remove()
      row.forgetIfDetached()
      syncFieldPickerExclusions()
      updateAddButton()
      if hadFocus {
        if let target = fallbackFocus, !target.hasAttribute("disabled") {
          target.focus()
        } else if let remainingRemove = grid.querySelector(".filter-bar-remove-btn"),
          !remainingRemove.hasAttribute("disabled")
        {
          remainingRemove.focus()
        } else {
          grid.querySelector(":scope > .filter-bar-apply")?.focus()
        }
      }
    }

    private func buildNewRow(
      field: SchemaEntry, rowIndex: Int
    ) -> (row: DOM.Element, picker: DOM.Element, valueControl: DOM.Element) {
      let prefix = idPrefix()
      let indexStr = intToString(rowIndex)
      let row = document.createElement("div")
      _ = row.classList.add("filter-bar-row")
      row.setAttribute(.role, .group)
      row.setAttribute("aria-label", FilterBarAria.rowLabel(for: field.label))
      row.setAttribute(data("row-index"), indexStr)
      row.setAttribute(data("first"), false)

      // Col 1: field picker via DropdownFactory (hydrated after row insertion)
      let picker = DropdownFactory.createElement(
        id: stringJoin([prefix, "-field-picker-", indexStr], separator: ""),
        name: stringJoin(["__field_", indexStr], separator: ""),
        hiddenLabel: FilterBarAria.fieldPickerLabel,
        options: schema.map { DropdownView.DropdownOption(value: $0.key, display: $0.label) },
        placeholder: "Field",
        selectedValue: field.key,
        class: "filter-bar-field-picker",
        fullWidth: true,
        clearable: false,
        hydrator: nil
      )
      row.appendChild(picker)

      let fieldID = stringJoin([prefix, "-", field.name, "-", indexStr], separator: "")
      // Col 2: value input (hydrated after row insertion)
      let valueControl = buildValueControl(id: fieldID, entry: field, value: "")
      row.appendChild(valueControl)

      // Col 3–4: remove button spanning both cols
      let btn = ButtonViewFactory.createElement(
        label: "",
        icon: IconView.subtractAlone,
        buttonColor: .gray,
        weight: .subtle,
        size: .large,
        type: .button,
        ariaLabel: FilterBarAria.removeLabel(for: field.label),
        class: "filter-bar-remove-btn"
      )
      row.appendChild(btn)

      return (row: row, picker: picker, valueControl: valueControl)
    }

    /// A number range's detached element; hydrated after DOM insertion via
    /// `hydrateNumberRangeInput(_:)`.
    private func numberRangeInput(id: String, entry: SchemaEntry, value: String) -> DOM.Element {
      NumberRangeInputFactory.createElement(
        id: id, name: entry.name, value: value, label: entry.label,
        ariaLabel: FilterBarAria.valueLabel(for: entry.label), fullWidth: true,
        class: "filter-bar-value-input", hydrator: nil)
    }

    /// Hydrates a mounted number range and its two inner text inputs (a number
    /// input's wheel scrolls the page, not its value).
    private func hydrateNumberRangeInput(_ element: DOM.Element) {
      numberRangeInputHydration.hydrate(element: element)
      for input in element.querySelectorAll(".text-input-view") {
        textInputHydration.hydrate(element: input)
      }
    }

    // MARK: - Helpers

    /// The field a new row starts on: the first not yet in use, else the first
    /// that may repeat. Nil when neither is left.
    private func nextField() -> SchemaEntry? {
      let usedKeys = usedFieldKeys()
      if let unused = schema.first(where: { entry in
        !usedKeys.contains(where: { stringEquals($0, entry.key) })
      }) {
        return unused
      }
      return schema.first(where: { $0.repeatable })
    }

    private func usedFieldKeys() -> [String] {
      var names: [String] = []
      let pickers = grid.querySelectorAll(".filter-bar-field-picker")
      for picker in pickers {
        if let hidden = picker.querySelector(#"input[type="hidden"]"#) as? HTML.HTMLInputElement {
          names.append(hidden.value)
        }
      }
      return names
    }

    private func nextRowIndex() -> Int {
      nextUniqueID()
    }
  }
#endif
