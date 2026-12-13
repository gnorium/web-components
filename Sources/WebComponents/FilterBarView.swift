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

  /// Smart filter bar: dynamic add/remove filter rows, Apply on row 1, in a
  /// `QueryCardView`.
  ///
  /// Layout (CSS grid, display:contents on rows):
  ///   Col 1: field picker  Col 2: value  Col 3: +/–  Col 4: Apply (row 1) or placeholder
  /// On a phone it stacks into one column, Apply last.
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
            filterRow(field: row.field, value: row.value, index: index, isFirst: index == 0, addExhausted: addExhausted)
          }
        }
        .class("filter-bar-grid")
        .data("schema", schemaJSON)
        .data("action", action)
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
          // On a phone the bar stacks: each part on its own line at full
          // width—field, value, the + or −—and Apply last, under every
          // filter.
          media(maxWidth(maxWidthBreakpointMobile)) {
            selector("&") {
              gridTemplateColumns("minmax(0, 1fr)").important()
            }
            descendant(".filter-bar-row[data-first='false'] .filter-bar-remove-btn") {
              gridColumn("auto").important()
            }
            descendant(".filter-bar-apply") {
              order(1).important()
            }
          }
        }
      }
      .build()
    }

    @HTMLBuilder
    private func filterRow(field: FilterField, value: String, index: Int, isFirst: Bool, addExhausted: Bool)
      -> some HTMLContent
    {
      div {
        // Col 1: field picker
        fieldPicker(activeField: field, rowIndex: index)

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
            ariaLabel: "Remove filter",
            class: "filter-bar-remove-btn",
            labelFontWeight: fontWeightSemiBold
          )
        }

        // Col 4: Apply (row 0 only—other rows have − spanning into this col)
        if isFirst {
          ButtonView(
            label: "Apply", icon: IconView(icon: { s in CheckIconView(size: s) }, size: ButtonView.ButtonSize.large.labelIconSize),
            buttonColor: .blue,
            weight: .solid,
            size: .large,
            type: .submit,
            class: "filter-bar-apply",
            labelFontWeight: fontWeightSemiBold
          )
        }
      }
      .class("filter-bar-row")
      .data("row-index", "\(index)")
      .data("first", isFirst)
    }

    @HTMLBuilder
    private func fieldPicker(activeField: FilterField, rowIndex: Int) -> some HTMLContent {
      DropdownView(
        id: "filter-field-picker-\(rowIndex)",
        name: "__field_\(rowIndex)",
        label: "",
        options: schema.map { DropdownView.DropdownOption(value: $0.key, display: $0.label) },
        placeholder: "Field",
        selectedValue: activeField.key,
        class: "filter-bar-field-picker",
        fullWidth: true
      )
    }

    @HTMLBuilder
    private func valueInput(field: FilterField, value: String, rowIndex: Int) -> some HTMLContent {
      switch field {
      case .text(let name, _, let placeholder, _):
        TextInputView(
          id: "filter-\(name)-\(rowIndex)",
          name: name,
          placeholder: placeholder,
          value: value,
          fullWidth: true,
          class: "filter-bar-value-input"
        )

      case .select(let name, let label, let options, _):
        DropdownView(
          id: "filter-\(name)-\(rowIndex)",
          name: name,
          label: "",
          options: options.map { DropdownView.DropdownOption(value: $0.value, display: $0.label) },
          placeholder: label,
          selectedValue: value.isEmpty ? nil : value,
          class: "filter-bar-value-select",
          fullWidth: true
        )

      case .combobox(let name, let label, let options, let searchURL, _):
        ComboboxView(
          id: "filter-\(name)-\(rowIndex)",
          name: name,
          ariaLabel: label,
          options: options.map { ComboboxView.Option(value: $0.value, display: $0.label) },
          selectedValue: value,
          placeholder: label,
          searchURL: searchURL,
          class: "filter-bar-value-input"
        )

      case .date(let name, _):
        DatePickerView(
          id: "filter-\(name)-\(rowIndex)",
          name: name,
          value: value,
          fullWidth: true,
          class: "filter-bar-value-input"
        )

      // A range's placeholder is its field's label, as a select's is.
      case .dateRange(let name, let label):
        DatePickerView(
          id: "filter-\(name)-\(rowIndex)",
          name: name,
          value: value,
          placeholder: label,
          fullWidth: true,
          class: "filter-bar-value-input",
          range: true
        )

      case .timeRange(let name, let label):
        TimeInputView(
          id: "filter-\(name)-\(rowIndex)",
          name: name,
          value: value,
          placeholder: label,
          range: true,
          fullWidth: true,
          class: "filter-bar-value-input"
        )

      case .numberRange(let name, let label):
        NumberRangeInputView(
          id: "filter-\(name)-\(rowIndex)",
          name: name,
          value: value,
          label: label,
          fullWidth: true,
          class: "filter-bar-value-input"
        )
      }
    }

    private func buildSchemaJSON() -> String {
      var parts: [String] = []
      for field in schema {
        switch field {
        case .text(let name, let label, let placeholder, let repeatable):
          parts.append(
            "{\"key\":\"\(field.key)\",\"name\":\"\(name)\",\"label\":\"\(label)\",\"type\":\"text\",\"repeatable\":\"\(repeatable)\",\"placeholder\":\"\(placeholder)\"}"
          )
        case .select(let name, let label, let options, let repeatable):
          let opts = options.map { "{\"\($0.value)\":\"\($0.label)\"}" }.joined(separator: ",")
          parts.append(
            "{\"key\":\"\(field.key)\",\"name\":\"\(name)\",\"label\":\"\(label)\",\"type\":\"select\",\"repeatable\":\"\(repeatable)\",\"options\":[\(opts)]}"
          )
        case .combobox(let name, let label, let options, let searchURL, let repeatable):
          let opts = options.map { "{\"\(Self.escaped($0.value))\":\"\(Self.escaped($0.label))\"}" }
            .joined(separator: ",")
          parts.append(
            "{\"key\":\"\(field.key)\",\"name\":\"\(name)\",\"label\":\"\(label)\",\"type\":\"combobox\",\"repeatable\":\"\(repeatable)\",\"searchURL\":\"\(Self.escaped(searchURL))\",\"options\":[\(opts)]}"
          )
        case .date(let name, let label):
          parts.append(
            "{\"key\":\"\(field.key)\",\"name\":\"\(name)\",\"label\":\"\(label)\",\"type\":\"date\"}"
          )
        case .dateRange(let name, let label):
          parts.append(
            "{\"key\":\"\(field.key)\",\"name\":\"\(name)\",\"label\":\"\(label)\",\"type\":\"daterange\"}"
          )
        case .timeRange(let name, let label):
          parts.append(
            "{\"key\":\"\(field.key)\",\"name\":\"\(name)\",\"label\":\"\(label)\",\"type\":\"timerange\"}"
          )
        case .numberRange(let name, let label):
          parts.append(
            "{\"key\":\"\(field.key)\",\"name\":\"\(name)\",\"label\":\"\(label)\",\"type\":\"numberrange\"}"
          )
        }
      }
      return "[\(parts.joined(separator: ","))]"
    }

    /// A value as the schema's JSON carries it: its quotes and backslashes
    /// escaped, which the client reads back (`unescaped`).
    static func escaped(_ value: String) -> String {
      value.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
    }
  }
#endif

// MARK: - WASM hydration

#if CLIENT
  import DesignTokens
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import WebAPIs
  import WebTypes

  public class FilterBarHydration: @unchecked Sendable {
    public static nonisolated(unsafe) var instance: FilterBarHydration?
    private let dropdownHydration = DropdownHydration()
    private let textInputHydration = TextInputHydration()
    private let datePickerHydration = DatePickerHydration()
    private let timeInputHydration = TimeInputHydration()
    private let numberRangeInputHydration = NumberRangeInputHydration()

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
      wireAddButton()
    }

    // MARK: - Setup

    private func parseSchema() {
      guard let raw = grid.getAttribute(data("schema")), !stringIsEmpty(raw) else { return }
      let objects = splitJSONObjects(raw)
      for obj in objects {
        guard let key = extractJSONString(obj, key: "key"),
          let name = extractJSONString(obj, key: "name"),
          let typeStr = extractJSONString(obj, key: "type")
        else { continue }
        let label = extractJSONString(obj, key: "label") ?? name
        let placeholder = extractJSONString(obj, key: "placeholder") ?? ""
        let isText = stringEquals(typeStr, "text")
        let isCombobox = stringEquals(typeStr, "combobox")
        let searchURL = extractJSONString(obj, key: "searchURL").map(unescaped) ?? ""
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
      _ = hiddenInput.addEventListener(.change) { [self] _ in
        self.onFieldChange(fieldKey: hiddenInput.value, row: row)
      }
    }

    private func onFieldChange(fieldKey: String, row: DOM.Element) {
      guard let entry = schema.first(where: { stringEquals($0.key, fieldKey) }) else { return }
      replaceValueInput(in: row, with: entry, value: "")
    }

    // MARK: - Value input swap

    private func replaceValueInput(in row: DOM.Element, with entry: SchemaEntry, value: String) {
      let fieldName = entry.name
      let placeholder = entry.placeholder
      let swapID = stringJoin(["filter-", fieldName, "-swap-", intToString(nextUniqueID())], separator: "")

      // Remove existing value input(s)
      if let existing = row.querySelector(".filter-bar-value-input") {
        existing.remove()
      }
      if let existing = row.querySelector(".filter-bar-value-select") {
        existing.remove()
      }

      // Insert before +/– button (col 3)
      let addOrRemoveBtn =
        row.querySelector(".filter-bar-add-btn") ?? row.querySelector(".filter-bar-remove-btn")

      if entry.isDate || entry.isDateRange {
        let picker = DatePickerFactory.createElement(
          id: swapID,
          name: fieldName,
          value: value,
          placeholder: entry.isDateRange ? entry.label : "Select a date",
          fullWidth: true,
          class: "filter-bar-value-input",
          range: entry.isDateRange,
          hydrator: datePickerHydration
        )
        row.insertBefore(picker, addOrRemoveBtn)
      } else if entry.isTimeRange {
        let input = TimeInputFactory.createElement(
          id: swapID,
          name: fieldName,
          value: value,
          placeholder: entry.label,
          range: true,
          fullWidth: true,
          class: "filter-bar-value-input",
          hydrator: timeInputHydration
        )
        row.insertBefore(input, addOrRemoveBtn)
      } else if entry.isNumberRange {
        let input = numberRangeInput(id: swapID, entry: entry, value: value)
        row.insertBefore(input, addOrRemoveBtn)
      } else if entry.isCombobox {
        let input = ComboboxFactory.createElement(
          id: swapID, name: fieldName, label: entry.label, options: optionsForField(entry.key),
          value: value, searchURL: entry.searchURL, class: "filter-bar-value-input")
        row.insertBefore(input, addOrRemoveBtn)
      } else if entry.isText {
        let input = TextInputFactory.createElement(
          id: swapID,
          name: fieldName,
          placeholder: placeholder,
          value: value,
          fullWidth: true,
          class: "filter-bar-value-input",
          hydrator: textInputHydration
        )
        row.insertBefore(input, addOrRemoveBtn)
      } else {
        let options = optionsForField(entry.key)
        let dropdown = DropdownFactory.createElement(
          id: swapID,
          name: fieldName,
          options: options,
          placeholder: entry.label,
          selectedValue: value.isEmpty ? nil : value,
          class: "filter-bar-value-select",
          fullWidth: true,
          hydrator: dropdownHydration
        )
        row.insertBefore(dropdown, addOrRemoveBtn)
      }
    }

    private func optionsForField(_ fieldKey: String) -> [DropdownView.DropdownOption] {
      guard let rawSchema = grid.getAttribute(data("schema")) else { return [] }
      guard let fromField = findAndSkip("\"key\":\"\(fieldKey)\"", in: rawSchema) else { return [] }
      guard let afterOptions = findAndSkip("\"options\":[", in: fromField) else { return [] }
      guard let optionsStr = findUntil("]", in: afterOptions) else { return [] }
      let objects = splitJSONObjects(optionsStr)
      var result: [DropdownView.DropdownOption] = []
      for obj in objects {
        guard let colonIdx = stringIndexOf(obj, ":") else { continue }
        let beforeColon = stringSubstring(obj, from: 0, to: colonIdx)
        let afterColon = stringSubstring(obj, from: colonIdx + 1)
        guard let optValue = extractFirstQuotedString(beforeColon),
          let optLabel = extractFirstQuotedString(afterColon)
        else { continue }
        result.append(DropdownView.DropdownOption(value: unescaped(optValue), display: unescaped(optLabel)))
      }
      return result
    }

    // MARK: - Add / Remove

    private func addRow() {
      guard let nextField = nextField() else { return }

      let row = buildNewRow(field: nextField, rowIndex: nextRowIndex())
      grid.appendChild(row)
      wireFieldPicker(in: row)
      wireRemoveButton(in: row)
      updateAddButton()
    }

    private func wireRemoveButton(in row: DOM.Element) {
      guard let btn = row.querySelector(".filter-bar-remove-btn") else { return }
      _ = btn.addEventListener(.click) { [self] _ in self.removeRow(row) }
    }

    private func removeRow(_ row: DOM.Element) {
      row.remove()
      updateAddButton()
    }

    private func buildNewRow(field: SchemaEntry, rowIndex: Int) -> DOM.Element {
      let row = document.createElement("div")
      _ = row.classList.add("filter-bar-row")
      row.setAttribute(data("row-index"), "\(rowIndex)")
      row.setAttribute(data("first"), false)

      // Col 1: field picker via DropdownFactory
      let picker = DropdownFactory.createElement(
        id: "filter-field-picker-\(rowIndex)",
        name: "__field_\(rowIndex)",
        options: schema.map { DropdownView.DropdownOption(value: $0.key, display: $0.label) },
        placeholder: "Field",
        selectedValue: field.key,
        class: "filter-bar-field-picker",
        fullWidth: true,
        hydrator: dropdownHydration
      )
      row.appendChild(picker)

      // Col 2: value input
      if field.isDate || field.isDateRange {
        let picker = DatePickerFactory.createElement(
          id: "filter-\(field.name)-\(rowIndex)",
          name: field.name,
          placeholder: field.isDateRange ? field.label : "Select a date",
          fullWidth: true,
          class: "filter-bar-value-input",
          range: field.isDateRange,
          hydrator: datePickerHydration
        )
        row.appendChild(picker)
      } else if field.isTimeRange {
        let input = TimeInputFactory.createElement(
          id: "filter-\(field.name)-\(rowIndex)",
          name: field.name,
          placeholder: field.label,
          range: true,
          fullWidth: true,
          class: "filter-bar-value-input",
          hydrator: timeInputHydration
        )
        row.appendChild(input)
      } else if field.isNumberRange {
        row.appendChild(numberRangeInput(id: "filter-\(field.name)-\(rowIndex)", entry: field, value: ""))
      } else if field.isCombobox {
        let input = ComboboxFactory.createElement(
          id: "filter-\(field.name)-\(rowIndex)", name: field.name, label: field.label,
          options: optionsForField(field.key), value: "", searchURL: field.searchURL, class: "filter-bar-value-input")
        row.appendChild(input)
      } else if field.isText {
        let input = TextInputFactory.createElement(
          id: "filter-\(field.name)-\(rowIndex)",
          name: field.name,
          placeholder: field.placeholder,
          fullWidth: true,
          class: "filter-bar-value-input",
          hydrator: textInputHydration
        )
        row.appendChild(input)
      } else {
        let options = optionsForField(field.key)
        let valueDropdown = DropdownFactory.createElement(
          id: "filter-\(field.name)-\(rowIndex)",
          name: field.name,
          options: options,
          placeholder: field.label,
          class: "filter-bar-value-select",
          fullWidth: true,
          hydrator: dropdownHydration
        )
        row.appendChild(valueDropdown)
      }

      // Col 3–4: remove button spanning both cols
      let btn = ButtonViewFactory.createElement(
        label: "",
        icon: IconView.subtractAlone,
        buttonColor: .gray,
        weight: .subtle,
        size: .large,
        type: .button,
        ariaLabel: "Remove filter",
        class: "filter-bar-remove-btn"
      )
      row.appendChild(btn)

      return row
    }

    /// A number range's two inputs, each bound as a text input is (a
    /// number input's wheel scrolls the page, not its value).
    private func numberRangeInput(id: String, entry: SchemaEntry, value: String) -> DOM.Element {
      let element = NumberRangeInputFactory.createElement(
        id: id, name: entry.name, value: value, label: entry.label, fullWidth: true,
        class: "filter-bar-value-input", hydrator: numberRangeInputHydration)
      for input in element.querySelectorAll(".text-input-view") {
        textInputHydration.hydrate(element: input)
      }
      return element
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

    // Splits "{...},{...}" into individual object strings. UTF-8 byte-safe.
    private func splitJSONObjects(_ str: String) -> [String] {
      let bytes = Array(str.utf8)
      let open = UInt8(ascii: "{")
      let close = UInt8(ascii: "}")
      var results: [String] = []
      var depth = 0
      var start = -1
      for (i, b) in bytes.enumerated() {
        if b == open {
          if depth == 0 { start = i }
          depth += 1
        } else if b == close {
          depth -= 1
          if depth == 0 && start >= 0 {
            results.append(stringSubstring(str, from: start, to: i + 1))
            start = -1
          }
        }
      }
      return results
    }

    // Returns substring after first occurrence of needle. UTF-8 byte-safe via stringIndexOf.
    private func findAndSkip(_ needle: String, in haystack: String) -> String? {
      guard let idx = stringIndexOf(haystack, needle) else { return nil }
      return stringSubstring(haystack, from: idx + needle.utf8.count)
    }

    // Returns substring before first occurrence of needle string. UTF-8 byte-safe.
    private func findUntil(_ needle: String, in str: String) -> String? {
      guard let idx = stringIndexOf(str, needle) else { return nil }
      return stringSubstring(str, from: 0, to: idx)
    }

    private func extractJSONString(_ obj: String, key: String) -> String? {
      let pattern = "\"\(key)\":"
      guard let after = findAndSkip(pattern, in: obj) else { return nil }
      return extractFirstQuotedString(after)
    }

    /// A schema string as written, its escaped quotes and backslashes read
    /// back (`FilterBarView.escaped`).
    private func unescaped(_ s: String) -> String {
      guard stringContains(s, "\\") else { return s }
      return stringReplace(stringReplace(s, "\\\"", "\""), "\\\\", "\\")
    }

    // Extracts first "..." string. UTF-8 byte-safe—handles ASCII JSON content.
    private func extractFirstQuotedString(_ s: String) -> String? {
      let bytes = Array(s.utf8)
      let quote = UInt8(ascii: "\"")
      let backslash = UInt8(ascii: "\\")
      var inString = false
      var escaped = false
      var start = -1
      for (i, b) in bytes.enumerated() {
        if escaped { escaped = false; continue }
        if b == backslash { escaped = true; continue }
        if b == quote {
          if inString { return stringSubstring(s, from: start, to: i) }
          inString = true
          start = i + 1
        }
      }
      return nil
    }
  }
#endif
