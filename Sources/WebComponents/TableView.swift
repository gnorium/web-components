#if SERVER
  import Foundation
#endif
import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import DesignTokens
import EmbeddedSwiftUtilities
import HTMLBuilder
import WebTypes

/// Keyboard actions supported by a `.table-resizer` vertical separator.
public enum TableResizerKeyboardAction: Equatable, Sendable {
  case adjustWidth(delta: Double)
  case autoFit
}

/// Pure keyboard-resizing and width-clamping helpers for `TableView` column
/// resizers (shared between SSR tests and Embedded Swift WASM hydration).
public enum TableResizerLogic {
  public static let defaultMinimumWidth: Double = 50.0
  public static let selectionMinimumWidth: Double = 44.0
  public static let maximumWidth: Double = 2000.0
  public static let step: Double = 16.0
  public static let largeStep: Double = 48.0

  /// Computes consistent initial ARIA bounds (`aria-valuemin`, optional
  /// `aria-valuenow`, and `aria-valuemax`) for a column resizer handle so that
  /// `min <= now <= max` always holds at SSR time.
  public static func initialBounds(
    declaredWidth: Int?,
    isSelection: Bool
  ) -> (min: Int, now: Int?, max: Int) {
    let maxBound = Int(maximumWidth)
    if isSelection {
      let minBound = Int(selectionMinimumWidth)
      let nowBound = min(max(declaredWidth ?? minBound, minBound), maxBound)
      return (min: minBound, now: nowBound, max: maxBound)
    }
    let defaultMin = Int(defaultMinimumWidth)
    guard let declared = declaredWidth else {
      return (min: defaultMin, now: nil, max: maxBound)
    }
    let minBound = declared > 0 ? min(defaultMin, declared) : defaultMin
    let nowBound = min(max(declared, minBound), maxBound)
    return (min: minBound, now: nowBound, max: maxBound)
  }

  /// Maps a `keydown` event on `.table-resizer` to a column resize action.
  /// RTL mirrors `ArrowLeft` / `ArrowRight` so moving toward the inline-end
  /// edge always widens the column.
  public static func action(
    key: String,
    shiftKey: Bool,
    ctrlKey: Bool = false,
    metaKey: Bool = false,
    altKey: Bool = false,
    isRTL: Bool
  ) -> TableResizerKeyboardAction? {
    if ctrlKey || metaKey || altKey { return nil }
    if stringEquals(key, "ArrowLeft") || stringEquals(key, "ArrowRight") {
      let amount = shiftKey ? largeStep : step
      let widens = isRTL ? stringEquals(key, "ArrowLeft") : stringEquals(key, "ArrowRight")
      return .adjustWidth(delta: widens ? amount : -amount)
    }
    if stringEquals(key, "Enter") || stringEquals(key, " ") || stringEquals(key, "Home") {
      return .autoFit
    }
    return nil
  }

  /// Clamps a proposed column width between the column's minimum floor and
  /// `maximumWidth`. `floor` defaults to `defaultMinimumWidth` (50px); narrow
  /// columns such as the 44px selection column pass their resolved floor.
  public static func clampedWidth(
    _ proposed: Double,
    minWidth: Double,
    floor minimumFloor: Double = defaultMinimumWidth
  ) -> Double {
    let floor = max(minimumFloor, minWidth)
    return min(max(proposed, floor), maximumWidth)
  }
}

/// A structural component used to arrange data in rows and columns.
public struct TableView: HTMLContent {
  public let captionContent: String
  public let hideCaption: Bool
  public let columns: [Column]
  public let data: [Row]
  public let useRowGroups: Bool
  public let showVerticalBorders: Bool
  public let selectionMode: SelectionMode?
  public let selectedRows: [String]
  public let sort: Sort?
  public let pending: Bool
  public let paginate: Bool
  public let paginationPosition: PaginationPosition
  public let paginationSizeDefault: Int
  /// The size of the pagination control itself. Small suits a dense table
  /// tucked inside a page; a table that is the page wants the normal one.
  public let paginationControlSize: PaginationView.Size
  public let totalItems: Int?
  public let totalPages: Int?
  public let currentPage: Int?
  /// A table the server sorts and pages: every sort header and page link
  /// is its URL. Nil sorts and pages the rows in the browser.
  public let serverQuery: ServerQuery?
  public let headerContent: [DOM.Node]
  public let theadContent: [DOM.Node]
  public let tbodyContent: [DOM.Node]
  public let tfootContent: [DOM.Node]
  public let footerContent: [DOM.Node]
  public let emptyStateContent: [DOM.Node]
  public let `class`: String

  public struct Column: Sendable {
    public let id: String
    public let label: String
    public let sortable: Bool
    public let align: Alignment
    public let width: CSS.LengthPercentage?
    public let minWidth: CSS.LengthPercentage?
    /// The column a phone gives its room to: on a narrow screen it takes
    /// whatever width the others leave, never under `priorityMinWidth`, and
    /// the others shrink to their content. At most one per table; at desktop
    /// widths it is a column like any other.
    public let priority: Bool
    /// A column as wide as its heading, whatever its values: a value longer
    /// than the heading fades out at its end and opens on a tap, like any
    /// other cell's. For a secondary column whose values are phrases, so the
    /// room goes to the columns that need it. At every width.
    public let fitsHeader: Bool

    public enum Alignment: Sendable {
      case start
      case center
      case end
      case number

      public var value: String {
        switch self {
        case .start: return "start"
        case .center: return "center"
        case .end: return "end"
        case .number: return "number"
        }
      }
    }

    public init(
      id: String,
      label: String,
      sortable: Bool = true,
      align: Alignment = .start,
      width: CSS.LengthPercentage? = nil,
      minWidth: CSS.LengthPercentage? = nil,
      priority: Bool = false,
      fitsHeader: Bool = false
    ) {
      self.id = id
      self.label = label
      self.sortable = sortable
      self.align = align
      self.width = width
      self.minWidth = minWidth
      self.priority = priority
      self.fitsHeader = fitsHeader
    }

    /// A table's declared width is its preferred data width. A heading needs
    /// its own floor: `Suggested At` must be able to name the column it heads.
    /// The 8px glyph allowance is deliberately generous for the 16px semibold
    /// header type, and the 24px accounts for the cell's horizontal padding.
    /// A column that fits its heading starts at that floor; the client then
    /// measures the heading exactly.
    var fittedHeaderWidth: Int? {
      let labelFloor = label.unicodeScalars.count * 8 + 24
      if fitsHeader { return labelFloor }
      guard let width, stringEndsWith(width.value, "px"),
        let requested = parseInt(stringRemoveSuffix(width.value, "px"))
      else { return nil }
      return max(requested, labelFloor)
    }

    public init(
      id: String,
      label: String,
      sortable: Bool = true,
      align: Alignment = .start,
      width: CSS.Length,
      priority: Bool = false,
      fitsHeader: Bool = false
    ) {
      self.init(
        id: id, label: label, sortable: sortable, align: align,
        width: CSS.LengthPercentage(width), priority: priority, fitsHeader: fitsHeader)
    }
  }

  public struct AttributePair: Sendable {
    public let key: String
    public let value: String
    public init(_ key: String, _ value: String) {
      self.key = key
      self.value = value
    }
  }

  public struct NodePair {
    public let key: String
    public let value: DOM.Node
    public init(_ key: String, _ value: DOM.Node) {
      self.key = key
      self.value = value
    }
  }

  /// The words a cell shows, however it is built—a bare string, a link, a
  /// chip. Used for the cell's title, so a value clipped at the cell's edge
  /// is never lost.
  /// A value with a short form for a phone: `full` on wider screens,
  /// `compact` (a language's code for its name, say) on a narrow one. The
  /// cell's title is the full value either way.
  public static func compact(_ full: DOM.Node, _ compact: String) -> DOM.Node {
    span {
      span { full }
        .class("table-cell-full")
      span { compact }
        .class("table-cell-compact")
        .ariaHidden(true)
    }
    .class("table-cell-compact-value")
    .build()
  }

  static func plainText(of node: DOM.Node) -> String {
    if let text = node as? DOM.Text { return text.content }
    guard let element = node as? DOM.Element else { return "" }
    // A compact value's short form: the title is the whole one.
    for (name, value) in element.attributes
    where stringEquals(name, "class") && stringEquals(value, "table-cell-compact") {
      return ""
    }
    var out: [UInt8] = []
    for child in element.children {
      let text = plainText(of: child)
      if stringIsEmpty(text) { continue }
      let bytes = text.utf8
      if let prev = out.last, let next = bytes.first {
        let prevSpace = prev == 0x20 || prev == 0x09 || prev == 0x0A || prev == 0x0D
        let nextSpace = next == 0x20 || next == 0x09 || next == 0x0A || next == 0x0D
        let nextPunct = next == 0x2C || next == 0x2E || next == 0x3A || next == 0x3B
          || next == 0x21 || next == 0x3F || next == 0x29 || next == 0x5D
        if !prevSpace && !nextSpace && !nextPunct {
          out.append(0x20)
        }
      }
      out.append(contentsOf: bytes)
    }
    return String(decoding: out, as: UTF8.self)
  }

  /// Resolves the accessible label for a row's selection checkbox or radio control:
  /// explicit `selectionLabel` when non-empty, else `"Select \(firstCellText)"`
  /// when non-empty, else `"Select row \(rowID)"` when non-empty, else `"Select row"`.
  public static func resolvedSelectionLabel(
    explicit: String?,
    firstCellText: String,
    rowID: String
  ) -> String {
    if let explicit {
      let trimmed = stringTrim(explicit)
      if !stringIsEmpty(trimmed) { return trimmed }
    }
    let trimmedCell = stringTrim(firstCellText)
    if !stringIsEmpty(trimmedCell) {
      return stringJoin(["Select ", trimmedCell], separator: "")
    }
    let trimmedID = stringTrim(rowID)
    if !stringIsEmpty(trimmedID) {
      return stringJoin(["Select row ", trimmedID], separator: "")
    }
    return "Select row"
  }

  /// Resolves the concise identifying text stored in `data-row-label` on `<tr>`
  /// when the caller did not supply a custom `("row-label", ...)` data attribute.
  public static func resolvedRowLabel(
    explicitSelectionLabel: String?,
    firstCellText: String,
    rowID: String
  ) -> String? {
    let trimmedCell = stringTrim(firstCellText)
    if !stringIsEmpty(trimmedCell) { return trimmedCell }
    if let explicitSelectionLabel {
      let trimmedExplicit = stringTrim(explicitSelectionLabel)
      if !stringIsEmpty(trimmedExplicit) { return trimmedExplicit }
    }
    let trimmedID = stringTrim(rowID)
    if !stringIsEmpty(trimmedID) { return trimmedID }
    return nil
  }

  /// Whether `TableInstance` owns a `.pagination-view` for client-side paging.
  /// Only pagers explicitly marked `data-pager-kind="table-client"` inside a
  /// client-paginated table (`data-paginate="true"`, `data-paginate-server="false"`)
  /// whose nearest enclosing `.table-view` matches the owning table are claimed.
  public static func ownsClientPager(
    tablePaginates: Bool,
    tableIsServerPaginated: Bool,
    pagerKind: String,
    closestTableID: Int32?,
    owningTableID: Int32
  ) -> Bool {
    guard tablePaginates && !tableIsServerPaginated else { return false }
    guard stringEquals(pagerKind, "table-client") else { return false }
    guard let closestTableID else { return false }
    return closestTableID == owningTableID
  }

  /// Expansion persists across pages, but a detail row only appears alongside its parent.
  static func isSubrowVisible(
    parentID: String?, visibleParentIDs: [String], expandedParentIDs: [String]
  ) -> Bool {
    guard let parentID, !stringIsEmpty(parentID) else { return false }
    return visibleParentIDs.contains { stringEquals($0, parentID) }
      && expandedParentIDs.contains { stringEquals($0, parentID) }
  }

  /// Parses a strict ASCII signed decimal matching `[+-]?[0-9]+(\.[0-9]+)?`
  /// (after optional leading/trailing ASCII whitespace) into normalized digits
  /// with leading integer zeros and trailing fraction zeros stripped.
  /// Zero (`0`, `-0.0`, `+0`) always normalizes to `isNegative = false`.
  private static func parseSignedDecimalKey(
    _ text: String
  ) -> (isNegative: Bool, integer: [UInt8], fraction: [UInt8])? {
    let trimmed = stringTrim(text)
    let bytes = Array(trimmed.utf8)
    guard !bytes.isEmpty else { return nil }
    var cursor = 0
    var isNegative = false
    if bytes[cursor] == 45 {  // '-'
      isNegative = true
      cursor += 1
    } else if bytes[cursor] == 43 {  // '+'
      cursor += 1
    }
    var integer: [UInt8] = []
    var sawIntDigit = false
    while cursor < bytes.count {
      let b = bytes[cursor]
      if b >= 48 && b <= 57 {
        sawIntDigit = true
        if !integer.isEmpty || b != 48 {
          integer.append(b)
        }
        cursor += 1
      } else {
        break
      }
    }
    guard sawIntDigit else { return nil }
    var fraction: [UInt8] = []
    if cursor < bytes.count {
      guard bytes[cursor] == 46 else { return nil }  // '.'
      cursor += 1
      var sawFracDigit = false
      while cursor < bytes.count {
        let b = bytes[cursor]
        guard b >= 48 && b <= 57 else { return nil }
        sawFracDigit = true
        fraction.append(b)
        cursor += 1
      }
      guard sawFracDigit else { return nil }
      while let last = fraction.last, last == 48 {
        fraction.removeLast()
      }
    }
    if integer.isEmpty && fraction.isEmpty {
      isNegative = false
    }
    return (isNegative: isNegative, integer: integer, fraction: fraction)
  }

  private static func compareParsedDecimalKeys(
    _ parsedA: (isNegative: Bool, integer: [UInt8], fraction: [UInt8]),
    _ parsedB: (isNegative: Bool, integer: [UInt8], fraction: [UInt8])
  ) -> Int {
    if parsedA.isNegative != parsedB.isNegative {
      return parsedA.isNegative ? -1 : 1
    }
    let magCmp: Int
    if parsedA.integer.count != parsedB.integer.count {
      magCmp = parsedA.integer.count < parsedB.integer.count ? -1 : 1
    } else {
      var found = 0
      for i in 0..<parsedA.integer.count {
        if parsedA.integer[i] != parsedB.integer[i] {
          found = parsedA.integer[i] < parsedB.integer[i] ? -1 : 1
          break
        }
      }
      if found != 0 {
        magCmp = found
      } else {
        let maxFrac = max(parsedA.fraction.count, parsedB.fraction.count)
        var fracCmp = 0
        for i in 0..<maxFrac {
          let byteA: UInt8 = i < parsedA.fraction.count ? parsedA.fraction[i] : 48
          let byteB: UInt8 = i < parsedB.fraction.count ? parsedB.fraction[i] : 48
          if byteA != byteB {
            fracCmp = byteA < byteB ? -1 : 1
            break
          }
        }
        magCmp = fracCmp
      }
    }
    if magCmp == 0 { return 0 }
    return parsedA.isNegative ? -magCmp : magCmp
  }

  /// Compares two strict ASCII signed decimal sort keys (`[+-]?[0-9]+(\.[0-9]+)?`)
  /// with arbitrary precision: exact sign, integer digit count (after stripping
  /// leading zeros), lexicographic integer digits, and right-zero-padded fraction
  /// digits. Avoids wasm32 `Int32` overflow and `Double` rounding.
  /// Returns `-1`, `0`, or `1`, or `nil` if either string is not a valid decimal key.
  public static func compareNumericSortKeys(_ a: String, _ b: String) -> Int? {
    guard let parsedA = parseSignedDecimalKey(a), let parsedB = parseSignedDecimalKey(b) else {
      return nil
    }
    return compareParsedDecimalKeys(parsedA, parsedB)
  }

  /// Whether plain cell text represents a missing value (`""` or `"—"`).
  public static func isMissingCellText(_ text: String) -> Bool {
    let trimmed = stringTrim(text)
    return stringIsEmpty(trimmed) || stringEquals(trimmed, "—")
  }

  /// Normalizes a formatted integer string (allowing ASCII thousands separators `,`
  /// and surrounding whitespace) into a strict ASCII signed integer string, kept
  /// strictly separate from machine `data-sort-value` parsing.
  public static func normalizedFormattedInt(_ text: String) -> String? {
    let trimmed = stringTrim(text)
    let bytes = Array(trimmed.utf8)
    guard !bytes.isEmpty else { return nil }
    var out: [UInt8] = []
    out.reserveCapacity(bytes.count)
    var cursor = 0
    if bytes[cursor] == 45 || bytes[cursor] == 43 {  // '-' or '+'
      out.append(bytes[cursor])
      cursor += 1
    }
    var sawDigit = false
    var previousWasComma = false
    while cursor < bytes.count {
      let b = bytes[cursor]
      if b == 44 {  // ','
        if !sawDigit || previousWasComma { return nil }
        previousWasComma = true
        cursor += 1
        continue
      }
      guard b >= 48 && b <= 57 else { return nil }
      sawDigit = true
      previousWasComma = false
      out.append(b)
      cursor += 1
    }
    guard sawDigit && !previousWasComma else { return nil }
    return String(decoding: out, as: UTF8.self)
  }

  /// Shared strict weak ordering predicate for table cells:
  /// missing values (`""`, `"—"`) always sort last and compare equivalent
  /// regardless of direction; non-missing keys are independently classified
  /// into numeric vs text categories (preserving valued-before-unvalued
  /// separation) and compared by arbitrary-precision numeric order or UTF-8
  /// lexical order within each category.
  public static func precedesSortKey(
    _ keyA: (text: String, valued: Bool),
    _ keyB: (text: String, valued: Bool),
    ascending: Bool
  ) -> Bool {
    let missingA = keyA.valued ? stringIsEmpty(stringTrim(keyA.text)) : isMissingCellText(keyA.text)
    let missingB = keyB.valued ? stringIsEmpty(stringTrim(keyB.text)) : isMissingCellText(keyB.text)
    if missingA || missingB {
      if missingA && missingB { return false }
      return !missingA
    }
    if keyA.valued != keyB.valued { return keyA.valued }

    let parsedA = keyA.valued
      ? parseSignedDecimalKey(keyA.text)
      : normalizedFormattedInt(keyA.text).flatMap(parseSignedDecimalKey)
    let parsedB = keyB.valued
      ? parseSignedDecimalKey(keyB.text)
      : normalizedFormattedInt(keyB.text).flatMap(parseSignedDecimalKey)

    let cmp: Int
    switch (parsedA, parsedB) {
    case (.some(let a), .some(let b)):
      cmp = compareParsedDecimalKeys(a, b)
    case (.some, .none):
      cmp = -1
    case (.none, .some):
      cmp = 1
    case (.none, .none):
      cmp = stringCompare(keyA.text, keyB.text)
    }
    return ascending ? cmp < 0 : cmp > 0
  }

  public struct Row {
    public let id: String?
    public let cells: [NodePair]
    public let groupID: String?  // Groups rows together - first row with groupID becomes collapsible header
    public let isGroupHeader: Bool  // True if this row is a group header (rendered with expand/collapse)
    public let url: String?  // When set, row becomes a navigable link
    public let customClass: String
    public let dataAttributes: [AttributePair]
    public let groupToggleLabel: String?
    public let selectionLabel: String?

    public init(
      id: String? = nil,
      cells: [NodePair],
      groupID: String? = nil,
      isGroupHeader: Bool = false,
      url: String? = nil,
      customClass: String = "",
      dataAttributes: [AttributePair] = [],
      groupToggleLabel: String? = nil,
      selectionLabel: String? = nil
    ) {
      self.id = id
      self.cells = cells
      self.groupID = groupID
      self.isGroupHeader = isGroupHeader
      self.url = url
      self.customClass = customClass
      self.dataAttributes = dataAttributes
      self.groupToggleLabel = groupToggleLabel
      self.selectionLabel = selectionLabel
    }

    #if SERVER
      public init(
        id: String? = nil,
        cells: [String: String],
        groupID: String? = nil,
        isGroupHeader: Bool = false,
        url: String? = nil,
        customClass: String = "",
        dataAttributes: [AttributePair] = [],
        groupToggleLabel: String? = nil,
        selectionLabel: String? = nil
      ) {
        var nodePairs: [NodePair] = []
        for (key, value) in cells {
          nodePairs.append(NodePair(key, DOM.Text(value)))
        }
        self.init(
          id: id,
          cells: nodePairs,
          groupID: groupID,
          isGroupHeader: isGroupHeader,
          url: url,
          customClass: customClass,
          dataAttributes: dataAttributes,
          groupToggleLabel: groupToggleLabel,
          selectionLabel: selectionLabel
        )
      }

      public init(
        id: String? = nil,
        cells: [String: DOM.Node],
        groupID: String? = nil,
        isGroupHeader: Bool = false,
        url: String? = nil,
        customClass: String = "",
        dataAttributes: [AttributePair] = [],
        groupToggleLabel: String? = nil,
        selectionLabel: String? = nil
      ) {
        var nodePairs: [NodePair] = []
        for (key, value) in cells {
          nodePairs.append(NodePair(key, value))
        }
        self.init(
          id: id,
          cells: nodePairs,
          groupID: groupID,
          isGroupHeader: isGroupHeader,
          url: url,
          customClass: customClass,
          dataAttributes: dataAttributes,
          groupToggleLabel: groupToggleLabel,
          selectionLabel: selectionLabel
        )
      }

      public init(
        _ view: TableRowView,
        groupToggleLabel: String? = nil,
        selectionLabel: String? = nil
      ) {
        var nodePairs: [NodePair] = []
        for cell in view.cells {
          nodePairs.append(NodePair(cell.columnID ?? "unknown", cell.build()))
        }
        self.init(
          id: view.id,
          cells: nodePairs,
          groupID: view.groupID,
          isGroupHeader: view.isGroupHeader,
          url: nil,
          customClass: view.class,
          dataAttributes: view.data,
          groupToggleLabel: groupToggleLabel,
          selectionLabel: selectionLabel
        )
      }
    #endif
  }

  public struct Sort: Sendable {
    public let columnID: String
    public let direction: Direction

    public enum Direction: Sendable {
      case ascending
      case descending

      public var value: String {
        switch self {
        case .ascending: return "asc"
        case .descending: return "desc"
        }
      }
    }

    public init(columnID: String, direction: Direction) {
      self.columnID = columnID
      self.direction = direction
    }
  }

  /// A server-sorted, server-paged table's one URL builder: its page's path
  /// and the query in force (a search, filters), which every sort header and
  /// page link keeps. A sort link goes to the first page; a page link keeps
  /// the sort in force.
  public struct ServerQuery: Sendable {
    public let path: String
    public let parameters: [Parameter]

    public struct Parameter: Sendable {
      public let name: String
      public let value: String

      public init(name: String, value: String) {
        self.name = name
        self.value = value
      }
    }

    public init(path: String, parameters: [Parameter] = []) {
      self.path = path
      self.parameters = parameters
    }

    /// `path?{parameters}&sort=…&order=…&page=…`, each value percent-encoded
    /// as `encodeURIComponent` does.
    public func url(sort: Sort?, page: Int) -> String {
      var pairs = parameters.map { "\($0.name)=\(Self.encode($0.value))" }
      if let sort {
        pairs.append("sort=\(Self.encode(sort.columnID))")
        pairs.append("order=\(sort.direction.value)")
      }
      pairs.append("page=\(page)")
      return "\(path)?\(stringJoin(pairs, separator: "&"))"
    }

    static func encode(_ string: String) -> String {
      let hex: [UInt8] = Array("0123456789ABCDEF".utf8)
      var bytes: [UInt8] = []
      for byte in Array(string.utf8) {
        let unreserved =
          (byte >= 65 && byte <= 90) || (byte >= 97 && byte <= 122) || (byte >= 48 && byte <= 57)
          || byte == 45 || byte == 95 || byte == 46 || byte == 33 || byte == 126 || byte == 42
          || byte == 39 || byte == 40 || byte == 41
        if unreserved {
          bytes.append(byte)
        } else {
          bytes.append(37)
          bytes.append(hex[Int(byte >> 4)])
          bytes.append(hex[Int(byte & 0xF)])
        }
      }
      return String(decoding: bytes, as: UTF8.self)
    }
  }

  public enum PaginationPosition: Sendable {
    case top
    case bottom
    case both

    public var value: String {
      switch self {
      case .top: return "top"
      case .bottom: return "bottom"
      case .both: return "both"
      }
    }
  }

  /// Selection mode for row selection
  public enum SelectionMode: Sendable {
    /// Multiple selection using checkboxes
    case multiple
    /// Single selection using radio buttons
    case single

    public var value: String {
      switch self {
      case .multiple: return "multiple"
      case .single: return "single"
      }
    }
  }

  public init(
    captionContent: String,
    hideCaption: Bool = false,
    columns: [Column] = [],
    data: [Row] = [],
    useRowGroups: Bool = false,
    showVerticalBorders: Bool = false,
    selectionMode: SelectionMode? = nil,
    selectedRows: [String] = [],
    sort: Sort? = nil,
    pending: Bool = false,
    paginate: Bool = false,
    paginationPosition: PaginationPosition = .bottom,
    paginationSizeDefault: Int = PaginationView.perPage,
    paginationControlSize: PaginationView.Size = .normal,
    totalItems: Int? = nil,
    totalPages: Int? = nil,
    currentPage: Int? = nil,
    serverQuery: ServerQuery? = nil,
    class: String = "",
    @HTMLBuilder header: () -> [DOM.Node] = { [] },
    @HTMLBuilder thead: () -> [DOM.Node] = { [] },
    @HTMLBuilder tbody: () -> [DOM.Node] = { [] },
    @HTMLBuilder tfoot: () -> [DOM.Node] = { [] },
    @HTMLBuilder footer: () -> [DOM.Node] = { [] },
    @HTMLBuilder emptyState: () -> [DOM.Node] = { [] }
  ) {
    self.captionContent = captionContent
    self.hideCaption = hideCaption
    self.columns = columns
    self.data = data
    self.useRowGroups = useRowGroups
    self.showVerticalBorders = showVerticalBorders
    self.selectionMode = selectionMode
    self.selectedRows = selectedRows
    self.sort = sort
    self.pending = pending
    self.paginate = paginate
    self.paginationPosition = paginationPosition
    self.paginationSizeDefault = max(1, paginationSizeDefault)
    self.paginationControlSize = paginationControlSize
    self.totalItems = totalItems
    self.totalPages = totalPages
    self.currentPage = currentPage
    self.serverQuery = serverQuery
    self.`class` = `class`
    self.headerContent = header()
    self.theadContent = thead()
    self.tbodyContent = tbody()
    self.tfootContent = tfoot()
    self.footerContent = footer()
    self.emptyStateContent = emptyState()
  }

  private static func hasClassToken(_ raw: String, _ token: String) -> Bool {
    let bytes = Array(raw.utf8)
    var start = 0
    var i = 0
    while i <= bytes.count {
      let isEnd = i == bytes.count
      let isSpace = !isEnd && (bytes[i] == 32 || bytes[i] == 9 || bytes[i] == 10 || bytes[i] == 13)
      if isEnd || isSpace {
        if i > start {
          let word = String(decoding: bytes[start..<i], as: UTF8.self)
          if stringEquals(word, token) { return true }
        }
        start = i + 1
      }
      i += 1
    }
    return false
  }

  private static func countTopLevelRows(in nodes: [DOM.Node]) -> Int {
    var count = 0
    for node in nodes {
      if let fragment = node as? DOM.DocumentFragment {
        count += countTopLevelRows(in: fragment.children)
      } else if let element = node as? DOM.Element, stringEquals(element.tag, "tr") {
        let cls = element.attributes.first(where: { stringEquals($0.0, "class") })?.1 ?? ""
        let excluded =
          hasClassToken(cls, "table-empty-row")
          || hasClassToken(cls, "table-sub-row")
          || hasClassToken(cls, "lemma-history-sub-row")
          || hasClassToken(cls, "table-group-child")
          || hasClassToken(cls, "batch-group-child")
        if !excluded {
          count += 1
        }
      }
    }
    return count
  }

  public func build() -> DOM.Node {
    let hasCustomHeader = !headerContent.isEmpty
    let hasCustomThead = !theadContent.isEmpty
    let hasCustomTbody = !tbodyContent.isEmpty
    let hasCustomTfoot = !tfootContent.isEmpty
    let hasFooter = !footerContent.isEmpty
    let hasEmptyState = !emptyStateContent.isEmpty
    // Custom tbody supplies its own rows (data often stays [])—not an empty table.
    let isEmpty = data.isEmpty && !pending && !hasCustomTbody

    // A grouped table pages by what a reader counts—the parent rows. Counting
    // every row made one antiphon with 413 runs read as "1–25 of 414", and the
    // first page was mostly that antiphon's own children.
    let topLevelCount =
      hasCustomTbody
      ? Self.countTopLevelRows(in: tbodyContent)
      : data.filter { ($0.groupID.map { _ in false } ?? true) || $0.isGroupHeader }.count
    let computedTotalItems = max(0, totalItems ?? topLevelCount)
    let computedTotalPages =
      totalPages
      ?? (computedTotalItems == 0 ? 1 : (computedTotalItems - 1) / paginationSizeDefault + 1)
    let safeTotalPages = max(1, computedTotalPages)
    let normalizedPage = max(1, min(safeTotalPages, currentPage ?? 1))

    let hasRenderedRows = !data.isEmpty || (hasCustomTbody && topLevelCount > 0)
    let startRange: Int
    let endRange: Int
    if hasRenderedRows && computedTotalItems > 0 {
      let (offset, offsetOverflow) = (normalizedPage - 1).multipliedReportingOverflow(by: paginationSizeDefault)
      if offsetOverflow || offset >= computedTotalItems {
        startRange = 0
        endRange = 0
      } else {
        startRange = offset + 1
        let (rawEnd, endOverflow) = offset.addingReportingOverflow(paginationSizeDefault)
        endRange = endOverflow ? computedTotalItems : min(rawEnd, computedTotalItems)
      }
    } else {
      startRange = 0
      endRange = 0
    }
    let paginationInfo = PaginationFooterView.showingResultsInfo(
      start: startRange, end: endRange, total: computedTotalItems)
    let idPrefix = Self.nextInstancePrefix()
    let pagerBaseURL = serverQuery?.url(sort: sort, page: normalizedPage)
    let previousURL: String
    let nextURL: String
    if let serverQuery {
      let previousPage = normalizedPage > 1 ? normalizedPage - 1 : 1
      let nextPage = normalizedPage < safeTotalPages ? normalizedPage + 1 : safeTotalPages
      previousURL = serverQuery.url(sort: sort, page: previousPage)
      nextURL = serverQuery.url(sort: sort, page: nextPage)
    } else {
      previousURL = "#"
      nextURL = "#"
    }

    var tableRoot = div {
      // Header
      if hasCustomHeader || !hideCaption {
        div {
          if hasCustomHeader {
            headerContent
          } else if !hideCaption {
            h2 { captionContent }
              .class("table-header-title")
          }
        }
        .class("table-header")
      }

      // Pagination (top)
      if paginate && (paginationPosition == .top || paginationPosition == .both) {
        PaginationFooterView(
          info: paginationInfo,
          pagination: PaginationView(
            currentPage: normalizedPage,
            totalPages: safeTotalPages,
            previousUrl: serverQuery != nil && normalizedPage > 1 ? previousURL : nil,
            nextUrl: serverQuery != nil && normalizedPage < safeTotalPages ? nextURL : nil,
            baseURL: pagerBaseURL,
            size: paginationControlSize,
            kind: serverQuery == nil ? "table-client" : "",
            previousDisabled: normalizedPage <= 1,
            nextDisabled: normalizedPage >= safeTotalPages,
            class: "table-pagination-controls"
          ),
          class: "table-pagination-top"
        )
      }

      // Table wrapper
      div {
        // The box owns the border; this owns the scrolling. A scrollbar is
        // drawn inside its own element's edge, so when the bordered box
        // scrolled, the bar lay across the bottom border and cut through
        // both rounded corners.
        div {
          table {
            // Column geometry belongs to the table model. Runtime resizing updates
            // these standard HTML width attributes rather than element styles.
            colgroup {
              if selectionMode != nil {
                col()
                  .class("table-col-selection")
                  .data("table-column-id", "selection")
                  .setAttribute("width", "44")
              }
              for column in columns {
                var columnElement = col().data("table-column-id", column.id)
                if let fittedHeaderWidth = column.fittedHeaderWidth {
                  columnElement = columnElement.setAttribute("width", "\(fittedHeaderWidth)")
                } else if let width = column.width {
                  columnElement = columnElement.setAttribute("width", width.value)
                }
                columnElement
              }
              col()
                .class("table-col-spacer")
                .setAttribute("width", "16")
            }

            caption { captionContent }
              .class("table-caption")
              .data("hidden", hideCaption)

            // thead
            if hasCustomThead {
              theadContent
            } else {
              thead {
                tr {
                  // Select all checkbox (only for multiple selection mode)
                  if let mode = selectionMode {
                    th {
                      if mode == .multiple {
                        div {
                          CheckboxView(
                            id: "\(idPrefix)-select-all",
                            name: "select-all",
                            checked: !selectedRows.isEmpty && selectedRows.count == data.count,
                            indeterminate: !selectedRows.isEmpty && selectedRows.count < data.count,
                            inline: true,
                            hideLabel: true
                          ) {
                            "Select all"
                          }
                        }
                        .class("table-selection-container")
                      }

                      // Column resizer separator handle
                      let selectionBounds = TableResizerLogic.initialBounds(declaredWidth: 44, isSelection: true)
                      var selectionResizer = div { "" }
                        .class("table-resizer")
                        .role(.separator)
                        .addingAttribute("aria-orientation", "vertical")
                        .tabindex(0)
                        .ariaLabel("Resize selection column")
                        .ariaValueMin(selectionBounds.min)
                        .ariaValueMax(selectionBounds.max)
                      if let selectionNow = selectionBounds.now {
                        selectionResizer = selectionResizer.ariaValueNow(selectionNow)
                      }
                      selectionResizer
                    }
                .scope(.col)
                    .data("table-column-id", "selection")
                    .data("align", "start")
                    .class("table-selection-header")
                  }

                  // Column headers
                  for column in columns {
                    let headerSortState: String = {
                      guard column.sortable else { return "" }
                      if let currentSort = sort, stringEquals(currentSort.columnID, column.id) {
                        return currentSort.direction == .ascending ? "ascending" : "descending"
                      }
                      return "none"
                    }()
                    let resizerLabel = stringIsEmpty(column.label)
                      ? (stringIsEmpty(column.id) ? "Resize column" : "Resize \(column.id) column")
                      : "Resize \(column.label) column"
                    let resizerBounds = TableResizerLogic.initialBounds(
                      declaredWidth: column.fittedHeaderWidth,
                      isSelection: false
                    )
                    var resizerNode = div { "" }
                      .class("table-resizer")
                      .role(.separator)
                      .addingAttribute("aria-orientation", "vertical")
                      .tabindex(0)
                      .ariaLabel(resizerLabel)
                      .ariaValueMin(resizerBounds.min)
                      .ariaValueMax(resizerBounds.max)
                    if let initialWidth = resizerBounds.now {
                      resizerNode = resizerNode.ariaValueNow(initialWidth)
                    }
                    var thNode = th {
                      if column.sortable {
                        button {
                          span { column.label }
                            .class("table-sort-label")

                          span {
                            AnimatedUpDownChevronView(
                              expanded: {
                                if let currentSort = sort,
                                  stringEquals(currentSort.columnID, column.id)
                                {
                                  if case .ascending = currentSort.direction { return true }
                                  return false
                                }
                                return false
                              }(),
                              // Beside the header: its text's size (user, 2026-11-05).
                              size: fontSizeMedium16
                            )
                          }
                          .class("table-sort-icon")
                          .ariaHidden(true)
                          .data("active", sort.map { stringEquals($0.columnID, column.id) } ?? false)
                        }
                        .class("table-sort-button")
                        .type(.button)
                        .data("column-id", column.id)
                        // A server-sorted table's header goes to its sort:
                        // this column ascending, or descending when it is
                        // already ascending.
                        .data("sort-url", serverQuery.map { query in
                          let ascending = sort.map {
                            stringEquals($0.columnID, column.id) && $0.direction == .ascending
                          } ?? false
                          return query.url(
                            sort: Sort(columnID: column.id, direction: ascending ? .descending : .ascending),
                            page: 1)
                        } ?? "")
                      } else {
                        div { column.label }
                          .class("table-header-label")
                      }

                      // Column resizer separator handle
                      resizerNode
                    }
                    .scope(.col)
                    .data("table-column-id", column.id)
                    .data("align", column.align.value)
                    .data("priority", column.priority)
                    .data("fits-header", column.fitsHeader)
                    .data("flex", column.width == nil && !column.fitsHeader ? "true" : "false")
                    .data("width", column.width != nil ? column.width!.value : "")
                    .class("table-column-header")
                    if !stringIsEmpty(headerSortState) {
                      thNode = thNode.addingAttribute("aria-sort", headerSortState)
                    }
                    thNode
                    .style {
                      // A column's width is its own, so it is written on the
                      // column. Under the one selector every column header
                      // shares, the last column built set every table's.
                      if let fittedHeaderWidth = column.fittedHeaderWidth {
                        width(px(fittedHeaderWidth))
                      } else if let colWidth = column.width {
                        width(colWidth)
                      } else {
                        width(.auto)
                      }
                      if let minW = column.minWidth {
                        minWidth(minW)
                      } else if column.fitsHeader {
                        minWidth(.maxContent)
                      }
                    }
                  }

                  th { "" }
                    .class("table-th-spacer")
                }
              }
              .class("table-thead")
            }

            // tbody
            if hasCustomTbody {
              tbody {
                tbodyContent
              }
              .class("table-tbody")
            } else {
              tbody {
                if !(isEmpty && hasEmptyState) {
                  let stripes = visibleStripes()
                  for (rowIndex, row) in data.enumerated() {
                    let rowID = row.id ?? intToString(rowIndex)
                    let isSelected = selectedRows.contains(where: {
                      stringEquals($0, rowID)
                    })
                    var isGroupChild = false
                    if let _ = row.groupID {
                      isGroupChild = !row.isGroupHeader
                    }

                    var hasUrl = false
                    if let _ = row.url {
                      hasUrl = true
                    }

                    let firstColumnPlainText: String = {
                      if let firstCol = columns.first,
                        let firstCell = row.cells.first(where: { stringEquals($0.key, firstCol.id) })?.value
                      {
                        return stringTrim(TableView.plainText(of: firstCell))
                      }
                      if let firstCell = row.cells.first?.value {
                        return stringTrim(TableView.plainText(of: firstCell))
                      }
                      return ""
                    }()
                    let rowSelectionLabel = TableView.resolvedSelectionLabel(
                      explicit: row.selectionLabel,
                      firstCellText: firstColumnPlainText,
                      rowID: rowID
                    )

                    var trNode = tr {
                      // Row selection (checkbox for multiple, radio for single)
                      if let mode = selectionMode {
                        td {
                          div {
                            if mode == .multiple {
                              CheckboxView(
                                id: "\(idPrefix)-row-\(rowID)",
                                name: "row-selection",
                                value: rowID,
                                checked: isSelected,
                                inline: true,
                                hideLabel: true,
                                inputAttributes: [("data-table-row-selection", "true")]
                              ) {
                                rowSelectionLabel
                              }
                            } else {
                              RadioView(
                                id: "\(idPrefix)-row-\(rowID)",
                                name: "\(idPrefix)-row-selection",
                                value: rowID,
                                checked: isSelected,
                                hideLabel: true,
                                inputAttributes: [("data-table-row-selection", "true")]
                              ) {
                                rowSelectionLabel
                              }
                            }
                          }
                          .class("table-selection-container")
                        }
                      }

                      // Row cells
                      for (cellIndex, column) in columns.enumerated() {
                        let cellContent: DOM.Node = row.cells.first(where: { stringEquals($0.key, column.id) })?.value ?? DOM.Text("")
                        let isFirstCell = cellIndex == 0
                        // A cell is one line and fades out where it is clipped
                        // (`edgeFadeView`), so the value it holds is also its
                        // title: hovering shows the
                        // whole of it rather than leaving the reader to guess.
                        // Links carry their own text down the tree, and a title
                        // is most wanted precisely where a long one is clipped.
                        let cellTitle = TableView.plainText(of: cellContent)
                        var unwrappedElement: HTML.HTMLElement? = nil
                        if let element = cellContent as? HTML.HTMLElement, (stringEquals(element.tag, "td") || stringEquals(element.tag, "th")) {
                          if isFirstCell && isGroupChild {
                            element.children.insert(
                              span { "" }
                                .class("table-group-indent").build(), at: 0)
                          }
                          unwrappedElement = element
                        }

                        if let element = unwrappedElement {
                          element
                        } else {
                          if useRowGroups && isFirstCell {
                            th {
                              // Group header gets keyboard-accessible disclosure button wrapping the chevron
                              if row.isGroupHeader, let gid = row.groupID {
                                let toggleLabel: String
                                if let custom = row.groupToggleLabel, !stringIsEmpty(custom) {
                                  toggleLabel = custom
                                } else {
                                  toggleLabel = stringJoin(["Toggle group ", gid], separator: "")
                                }
                                button {
                                  AnimatedRightDownChevronView(
                                    id: stringJoin(["table-group-", gid], separator: ""),
                                    expanded: false,
                                    // Beside the header: its 22px line.
                                    size: lineHeightSmall22
                                  )
                                }
                                .type(.button)
                                .class("table-group-toggle")
                                .ariaExpanded(false)
                                .ariaLabel(toggleLabel)
                              }
                              // Child rows get indentation
                              if isGroupChild {
                                span { "" }
                                  .class("table-group-indent")
                              }
                              cellContent
                            }
                            .scope(.row)
                            .data("align", column.align.value)
                            .data("priority", column.priority)
                          } else {
                            td {
                              // Child rows get indentation on first cell
                              if isGroupChild && isFirstCell {
                                span { "" }
                                  .class("table-group-indent")
                              }
                              div {
                                if isFirstCell, let url = row.url {
                                  LinkView(url: url) {
                                    cellContent
                                  }
                                } else {
                                  cellContent
                                }
                              }
                              .class("table-cell-content")
                              .data("edge-fade-view", "expand")
                            }
                            .data("align", column.align.value)
                            .data("priority", column.priority)
                            .data("fits-header", column.fitsHeader)
                            .title(cellTitle)
                          }
                        }
                      }

                      // Row cells spacer for beautiful edge-to-edge zebra stripe backgrounds
                      td { "" }
                        .class("table-td-spacer")
                    }

                    // Apply standard attributes
                    trNode = trNode
                      .data("row-id", rowID)
                      .data("group-id", row.groupID ?? "")
                      .data("is-group-header", row.isGroupHeader ? "true" : "")
                      .data("url", row.url ?? "")
                      .class(
                        buildRowClass(
                          isSelected: isSelected,
                          isGroupHeader: row.isGroupHeader,
                          isGroupChild: isGroupChild,
                          hasUrl: hasUrl,
                          isLast: rowIndex == data.count - 1,
                          isEven: stripes[rowIndex],
                          isInitiallyCollapsed: isGroupChild || stringContains(row.customClass, "table-row-collapsed"),
                          customClass: row.customClass
                        )
                      )

                    // Apply custom data attributes
                    var hasCustomRowLabel = false
                    for pair in row.dataAttributes {
                      if stringEquals(pair.key, "row-label") {
                        hasCustomRowLabel = true
                      }
                      trNode = trNode.data(pair.key, pair.value)
                    }
                    if !hasCustomRowLabel,
                      let autoRowLabel = TableView.resolvedRowLabel(
                        explicitSelectionLabel: row.selectionLabel,
                        firstCellText: firstColumnPlainText,
                        rowID: rowID
                      )
                    {
                      trNode = trNode.data("row-label", autoRowLabel)
                    }

                    trNode
                  }
                }
              }
              .class("table-tbody")
            }

            // tfoot
            if hasCustomTfoot {
              tfoot {
                tfootContent
              }
              .class("table-tfoot")
            }
          }
          .class(
            showVerticalBorders ? "table-table table-table-borders-vertical" : "table-table"
          )
          if isEmpty && hasEmptyState && !hasCustomTbody {
            div {
              emptyStateContent
            }
            .class("table-empty-state-content")
          }
        }
        .class("table-scroll")
      }
      .class("table-inner-wrapper")

      // Pagination (bottom)
      if paginate && (paginationPosition == .bottom || paginationPosition == .both) {
        PaginationFooterView(
          info: paginationInfo,
          pagination: PaginationView(
            currentPage: normalizedPage,
            totalPages: safeTotalPages,
            previousUrl: serverQuery != nil && normalizedPage > 1 ? previousURL : nil,
            nextUrl: serverQuery != nil && normalizedPage < safeTotalPages ? nextURL : nil,
            baseURL: pagerBaseURL,
            size: paginationControlSize,
            kind: serverQuery == nil ? "table-client" : "",
            previousDisabled: normalizedPage <= 1,
            nextDisabled: normalizedPage >= safeTotalPages,
            class: "table-pagination-controls"
          ),
          class: "table-pagination-bottom"
        )
      }

      // Footer
      if hasFooter {
        div {
          footerContent
        }
        .class("table-footer")
      }
    }
    .class(stringIsEmpty(`class`) ? "table-view\(isEmpty ? " table-empty" : "")\(pending ? " table-pending" : "")" : "table-view\(isEmpty ? " table-empty" : "")\(pending ? " table-pending" : "") \(`class`)")
    .data("selection-mode", selectionMode?.value ?? "")
    .data("paginate", paginate ? "true" : "false")
    .data("paginate-server", serverQuery == nil ? "false" : "true")
    .data("current-page", intToString(normalizedPage))
    .data("pagination-size", intToString(paginationSizeDefault))
    .data("sort-column", sort?.columnID ?? "")
    .data("sort-order", sort?.direction.value ?? "")
    if let explicitTotal = totalItems {
      tableRoot = tableRoot.data("total-items", intToString(max(0, explicitTotal)))
    } else if serverQuery != nil && !hasCustomTbody {
      tableRoot = tableRoot.data("total-items", intToString(computedTotalItems))
    }
    return tableRoot
    .style {
      selector("&") {
        width(perc(100))
        display(.flex)
        flexDirection(.column)
        gap(spacing16)
        minHeight(0)
        CSS.Property("isolation", "isolate")
      }
      selector("&.table-empty .table-row-link", "&.table-pending .table-row-link", "&.table-empty tr[data-url]:not([data-url=''])", "&.table-pending tr[data-url]:not([data-url=''])") { cursor(.default).important() }
      selector("&.table-empty .table-sort-button", "&.table-pending .table-sort-button") { cursor(.default).important() }
      selector("&.table-empty .table-sort-button:hover", "&.table-pending .table-sort-button:hover", "&.table-empty .table-sort-button:active", "&.table-pending .table-sort-button:active") { color(.inherit).important() }
      selector("&.table-empty .table-sort-button:hover .table-sort-icon", "&.table-pending .table-sort-button:hover .table-sort-icon") { color(.inherit).important() }
      selector("&.table-pending .table-pagination") {
        opacity(0.5)
        pointerEvents(.none)
      }
      selector("& .table-group-header td", "& .table-row:not(.table-group-child):not(.table-sub-row):not(.lemma-history-sub-row) td", "& .table-row-view:not(.table-group-child):not(.table-sub-row):not(.lemma-history-sub-row) td", "& .table-tbody tr:not(.table-group-child):not(.table-sub-row):not(.lemma-history-sub-row) td") {
        position(.relative)
        zIndex(zIndexStacking3)
        backgroundColor(.inherit)
      }
      selector("& .table-group-child", "& .batch-group-child") {
        transition((.transform, .opacity), transitionDurationMedium, transitionTimingFunctionSystem)
      }
      selector("& .table-group-child td", "& .batch-group-child td") {
        position(.relative)
        zIndex(zIndexStacking2)
        backgroundColor(.inherit)
      }
      selector("& .lemma-history-sub-row", "& .table-sub-row") {
        transition((.transform, .opacity), transitionDurationMedium, transitionTimingFunctionSystem)
      }
      selector("& .lemma-history-sub-row td", "& .table-sub-row td") {
        position(.relative)
        zIndex(zIndexStacking1)
        backgroundColor(.inherit)
      }
      descendant(".table-row-collapsed") {
        pointerEvents(.none)
        opacity(0)
        transform(translateY(perc(-100)))
      }
      descendant(".table-row-hidden") { display(.none).important() }
      descendant(".table-sort-icon[data-active='false']") { display(.none) }
      descendant(".table-sort-icon[data-active='true']") {
        display(.inlineFlex)
        color(.currentColor)
      }
      selector("& .table-group-header .animated-right-down-chevron-view", "& .lemma-history-toggle", "& .table-subrow-toggle") { cursor(.pointer) }
      descendant(".table-group-toggle") {
        display(.inlineFlex)
        alignItems(.center)
        justifyContent(.center)
        backgroundColor(backgroundColorTransparent)
        border(.none)
        padding(0)
        color(.inherit)
        cursor(cursorBaseHover)
        pseudoClass(.focusVisible) {
          outline(borderWidthThick, .solid, borderColorBlueFocus)
          outlineOffset(px(2))
        }
      }
      selector("&.table-measure-root") {
        position(.absolute).important()
        visibility(.hidden).important()
        top(px(-9999)).important()
        left(px(-9999)).important()
        width(.auto).important()
        height(.auto).important()
      }
      descendant(".table-measure-table") {
        tableLayout(.auto).important()
        width(.auto).important()
        display(.table).important()
      }
      descendant(".table-measure-cell") {
        display(.tableCell).important()
        width(.auto).important()
        minWidth(.auto).important()
        maxWidth(.none).important()
        overflow(.visible).important()
        textOverflow(.clip).important()
        whiteSpace(.nowrap).important()
      }
      selector("& .table-measure-cell *") {
        overflow(.visible).important()
        textOverflow(.clip).important()
        flexShrink(0).important()
        whiteSpace(.nowrap).important()
      }
      descendant(".table-measure-sort-button") {
        display(.inlineFlex).important()
        alignItems(.center).important()
        gap(spacing8).important()
        width(.auto).important()
        minWidth(.auto).important()
        maxWidth(.none).important()
      }
      selector("& .table-measure-sort-button span:not(.table-sort-icon)") {
        display(.inline).important()
        width(.auto).important()
        minWidth(.auto).important()
        maxWidth(.none).important()
        flexShrink(0).important()
      }
      selector("& .table-measure-sort-button .table-sort-icon", "& .table-measure-sort-button .table-sort-icon svg") {
        display(.inlineFlex).important()
        flexShrink(0).important()
      }
      selector("& .table-measure-sort-button .table-sort-icon") {
        alignItems(.center).important()
        justifyContent(.center).important()
        marginInlineStart(0).important()
      }
      descendant(".table-header") {
        display(.flex)
        alignItems(.center)
        justifyContent(.spaceBetween)
        gap(spacing12)
        padding(spacing12)
      }
      descendant(".table-header-title") {
        fontFamily(typographyFontSans)
        fontSize(fontSizeLarge18)
        fontWeight(fontWeightSemiBold)
        color(colorBase)
        margin(0)
      }
      // A compact value shows its short form only on a phone.
      descendant(".table-cell-compact") { display(.none) }
      // On a phone a table with a priority column gives it the room: the
      // table lays out by its content, at the box's width, every other
      // column shrinks to its content (its heading included, never cut),
      // and the priority column takes what is left, at least 20 characters
      // of it, fading where its values run on. Resized widths (the colgroup)
      // take precedence after an explicit drag on either screen size.
      media(maxWidth(maxWidthBreakpointMobile)) {
        selector("& .table-table:not([data-manually-resized='true']):has(th[data-priority='true'])") {
          tableLayout(.auto).important()
          width(perc(100)).important()
        }
        selector("& .table-table:not([data-manually-resized='true']):has(th[data-priority='true']) col") {
          width(.auto).important()
        }
        selector(
          "& .table-table:not([data-manually-resized='true']):has(th[data-priority='true']) th[data-table-column-id]:not([data-priority='true'])",
          "& .table-table:not([data-manually-resized='true']):has(th[data-priority='true']) td[data-priority='false']",
          "& .table-table:not([data-manually-resized='true']):has(th[data-priority='true']) th[scope='row'][data-priority='false']"
        ) {
          width(px(1)).important()
          minWidth(0).important()
        }
        selector("& .table-table:not([data-manually-resized='true']) th[data-priority='true']", "& .table-table:not([data-manually-resized='true']) td[data-priority='true']") {
          width(perc(100)).important()
          maxWidth(0).important()
          minWidth(ch(20)).important()
        }
        descendant(".table-cell-full") { display(.none).important() }
        descendant(".table-cell-compact") { display(.inline).important() }
      }
      descendant(".table-caption") {
        fontFamily(typographyFontSans)
        fontSize(fontSizeMedium16)
        fontWeight(fontWeightSemiBold)
        color(colorBase)
        textAlign(.start)
        padding(spacing12)
      }
      descendant(".table-caption[data-hidden='true']") {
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
      descendant(".table-inner-wrapper") {
        position(.relative)
        CSS.Property("overflow", "clip")
        border(borderWidthBase, .solid, borderColorSubtle)
        borderRadius(borderRadiusBase)
        backgroundColor(backgroundColorBase)
        width(perc(100))
        display(.flex)
        flexDirection(.column)
        flexShrink(0)
        minHeight(0)
      }
      descendant(".table-scroll") {
        overflowX(.auto)
        overflowY(.hidden)
        flexShrink(0)
        // No reserved scrollbar gutter: the header and the stripes span the
        // box's whole inner width. The last column's 16px spacer (header and
        // cells) keeps its label clear of an overlay scrollbar; a classic one
        // takes its own width from the box when it appears.
        // The same curve as the box it sits in, so the bar's ends are clipped
        // by the corners instead of squaring them off.
        borderRadius(borderRadiusBase)
        width(perc(100))
        display(.flex)
        minWidth(0)
        minHeight(0)
      }
      selector("&.table-empty .table-inner-wrapper") {
        minHeight(px(160))
      }
      selector("&.table-empty .table-scroll") {
        flexDirection(.column)
        alignItems(.flexStart)
        CSS.Property("container-type", "inline-size")
      }
      selector("& .table-scroll::-webkit-scrollbar-track", "& .table-scroll::-webkit-scrollbar-track-piece", "& .table-scroll::-webkit-scrollbar-corner") {
        backgroundColor(.transparent).important()
      }
      descendant(".table-table") {
        tableLayout(.fixed)
        borderCollapse(.separate)
        borderSpacing(0)
        fontFamily(typographyFontSans)
        fontSize(fontSizeMedium16)
        color(colorBase)
        width(perc(100))
      }
      selector("& .table-row:nth-child(even)", "& .table-row-view:nth-child(even)", "& .table-tbody tr:nth-child(even)") { backgroundColor(backgroundColorStripe) }
      selector("& .table-row:nth-child(odd)", "& .table-row-view:nth-child(odd)", "& .table-tbody tr:nth-child(odd)") { backgroundColor(backgroundColorBase) }
      descendant(".table-row-even") { backgroundColor(backgroundColorStripe).important() }
      descendant(".table-row-odd") { backgroundColor(backgroundColorBase).important() }
      descendant(".table-row-last") { borderBlockEnd(.none).important() }
      descendant(".table-td-spacer") {
        backgroundColor(.inherit).important()
        width(px(16)).important()
        minWidth(px(16)).important()
        borderInlineEndWidth(0).important()
        padding(0).important()
      }
      descendant(".table-tbody tr") { cursor(.default) }
      selector("& .table-tbody tr[data-url]:not([data-url=''])", "& .table-tbody tr.table-row-link") {
        cursor(cursorBaseHover)
        transition(transitionPropertyBase, transitionDurationBase, transitionTimingFunctionUser)
      }
      // Link-row hover/active states exclude empty/pending tables and row-internal
      // controls (selection checkboxes/radios and group/subrow chevrons) directly,
      // rather than overriding them with `background-color: transparent !important`,
      // so shaded zebra-striped rows keep `--background-color-stripe` instead of
      // flashing `--background-color-base`.
      selector(
        "&:not(.table-empty):not(.table-pending) .table-tbody tr[data-url]:not([data-url='']):hover:not(:has(.table-selection-container:hover, .table-selection-container:active, .table-group-toggle:hover, .table-group-toggle:active, .animated-right-down-chevron-view:hover, .animated-right-down-chevron-view:active, .animated-chevron-container:hover, .animated-chevron-container:active, .animated-chevron:hover, .animated-chevron:active, .lemma-history-toggle:hover, .lemma-history-toggle:active, .table-subrow-toggle:hover, .table-subrow-toggle:active))",
        "&:not(.table-empty):not(.table-pending) .table-tbody tr.table-row-link:hover:not(:has(.table-selection-container:hover, .table-selection-container:active, .table-group-toggle:hover, .table-group-toggle:active, .animated-right-down-chevron-view:hover, .animated-right-down-chevron-view:active, .animated-chevron-container:hover, .animated-chevron-container:active, .animated-chevron:hover, .animated-chevron:active, .lemma-history-toggle:hover, .lemma-history-toggle:active, .table-subrow-toggle:hover, .table-subrow-toggle:active))"
      ) { backgroundColor(backgroundColorStripeHover).important() }
      selector(
        "&:not(.table-empty):not(.table-pending) .table-tbody tr[data-url]:not([data-url='']):active:not(:has(.table-selection-container:hover, .table-selection-container:active, .table-group-toggle:hover, .table-group-toggle:active, .animated-right-down-chevron-view:hover, .animated-right-down-chevron-view:active, .animated-chevron-container:hover, .animated-chevron-container:active, .animated-chevron:hover, .animated-chevron:active, .lemma-history-toggle:hover, .lemma-history-toggle:active, .table-subrow-toggle:hover, .table-subrow-toggle:active))",
        "&:not(.table-empty):not(.table-pending) .table-tbody tr.table-row-link:active:not(:has(.table-selection-container:hover, .table-selection-container:active, .table-group-toggle:hover, .table-group-toggle:active, .animated-right-down-chevron-view:hover, .animated-right-down-chevron-view:active, .animated-chevron-container:hover, .animated-chevron-container:active, .animated-chevron:hover, .animated-chevron:active, .lemma-history-toggle:hover, .lemma-history-toggle:active, .table-subrow-toggle:hover, .table-subrow-toggle:active))"
      ) { backgroundColor(backgroundColorStripeActive).important() }
      selector("& .table-table-borders-vertical td:last-child", "& .table-table-borders-vertical th:last-child") { borderInlineEnd(.none) }
      // Owned cell content clips and fades without overriding component-owned
      // flex controls (`.table-selection-container`, `.table-sort-button`,
      // `.table-group-toggle`, `.table-resizer`).
      descendant(".table-cell-content") {
        whiteSpace(.nowrap)
        textOverflow(.clip)
        display(.block)
        width(perc(100))
      }
      // Low-specificity fallback for custom `tbody` cells that place bare
      // `<div>`/`<span>` directly inside `<td>`. Because `:where(...)` adds
      // zero specificity, component-owned flex controls always win.
      selector(
        ":where(& .table-table td > div:not(.table-resizer):not(.table-empty-state-content):not(.table-selection-container))",
        ":where(& .table-table td > span:not(.table-group-indent))"
      ) {
        whiteSpace(.nowrap)
        textOverflow(.clip)
        display(.block)
        width(perc(100))
      }
      // A value too long for its column fades out at each edge that hides
      // some of it and scrolls sideways, and on a phone a tap on it shows the
      // whole of it (EdgeFadeView.swift).
      edgeFadeView(
        "& .table-cell-content",
        ":where(& .table-table td > div:not(.table-resizer):not(.table-empty-state-content):not(.table-selection-container))",
        ":where(& .table-table td > span:not(.table-group-indent))"
      )
      // Draw a single rectangular focus outline around a cell link (rather
      // than fragmented per-line inline outlines when expanded/focused).
      selector("& .table-table td > .table-cell-content > a.link-view:only-child") {
        display(.inlineBlock)
        maxWidth(perc(100))
      }
      // A column that fits its heading: its values ask for no width of their
      // own (a table laid out by its content sizes the column by the heading
      // alone) and fill whatever the column has.
      selector(
        "& .table-table td[data-fits-header='true'] > .table-cell-content",
        ":where(& .table-table td[data-fits-header='true'] > div:not(.table-resizer):not(.table-selection-container))",
        ":where(& .table-table td[data-fits-header='true'] > span:not(.table-group-indent))"
      ) {
        width(0).important()
        minWidth(perc(100)).important()
      }
      // A column width is a starting size for its values. Its heading is the
      // only name a reader has for those values, so custom header content may
      // enlarge the column without abbreviation while leaving owned flex
      // controls (`.table-sort-button`, `.table-group-toggle`,
      // `.table-selection-container`) in control of their own layout.
      selector(
        ":where(& .table-table th > div:not(.table-resizer):not(.table-selection-container))",
        ":where(& .table-table th > button:not(.table-group-toggle):not(.table-sort-button))",
        ":where(& .table-table th > span)"
      ) {
        width(.maxContent)
        whiteSpace(.nowrap)
        textOverflow(.clip)
        overflow(.visible)
      }
      descendant(".table-thead") {
        backgroundColor(backgroundColorNeutralSubtle)
        borderBlockEnd(borderWidthBase, .solid, borderColorSubtle)
        height(px(44))
        minHeight(px(44))
        maxHeight(px(44))
      }
      descendant(".table-tfoot") {
        backgroundColor(backgroundColorNeutralSubtle)
        borderBlockStart(borderWidthBase, .solid, borderColorSubtle)
        fontWeight(fontWeightSemiBold)
      }
      selector("& .table-thead th", "& .table-tbody th") {
        backgroundColor(.inherit)
        // A cell: 8 on every side, the row 44 (user, 2026-10-10).
        padding(spacing8)
        fontFamily(typographyFontSans)
        fontSize(fontSizeMedium16)
        fontWeight(fontWeightSemiBold)
        lineHeight(lineHeightSmall22)
        color(colorEmphasized)
        height(px(44))
        minHeight(px(44))
        maxHeight(px(44))
        boxSizing(.borderBox)
        verticalAlign(.middle)
        overflow(.visible)
        whiteSpace(.nowrap)
        // A header is the column's name; a name shortened to "Atte…" is no
        // name. `max-content` keeps the column at least as wide as its label,
        // whatever width the caller asked for.
        minWidth(.maxContent)
        textAlign(.start)
      }
      selector("& .table-tbody td", "& .table-tfoot td") {
        backgroundColor(.inherit)
        // A cell: 8 on every side, the row 44 (user, 2026-10-10).
        padding(spacing8)
        height(px(44))
        minHeight(px(44))
        maxHeight(px(44))
        boxSizing(.borderBox)
        verticalAlign(.middle)
        overflow(.hidden)
        textOverflow(.clip)
        whiteSpace(.nowrap)
        minWidth(0)
        textAlign(.start)
      }
      selector(
        "& .table-tbody td:has(> [data-edge-fade-expanded='true'])",
        "& .table-tbody td:has(> [data-edge-fade-view='expand']:has(:focus-visible))"
      ) {
        height(.auto)
        maxHeight(.none)
        overflow(.visible)
      }
      selector(
        "& .table-thead th[data-align='center']",
        "& .table-tbody th[data-align='center']",
        "& .table-tfoot th[data-align='center']",
        "& .table-tbody td[data-align='center']",
        "& .table-tfoot td[data-align='center']",
        "& [data-align='center']"
      ) { textAlign(.center) }
      selector(
        "& .table-thead th[data-align='end']",
        "& .table-tbody th[data-align='end']",
        "& .table-tfoot th[data-align='end']",
        "& .table-tbody td[data-align='end']",
        "& .table-tfoot td[data-align='end']",
        "& [data-align='end']"
      ) { textAlign(.end) }
      selector(
        "& .table-thead th[data-align='number']",
        "& .table-tbody th[data-align='number']",
        "& .table-tfoot th[data-align='number']",
        "& .table-tbody td[data-align='number']",
        "& .table-tfoot td[data-align='number']",
        "& [data-align='number']"
      ) { textAlign(.end) }
      selector(
        "& .table-thead th[data-align='end'] > .table-sort-button",
        "& .table-thead th[data-align='number'] > .table-sort-button",
        "& .table-thead th[data-align='end'] > .table-header-label",
        "& .table-thead th[data-align='number'] > .table-header-label"
      ) {
        marginInlineStart(.auto)
      }
      selector(
        "& .table-thead th[data-align='center'] > .table-sort-button",
        "& .table-thead th[data-align='center'] > .table-header-label"
      ) {
        marginInline(.auto)
      }
      // Every digit one width, so dates, times and counts line up down a
      // column without padding the text: "2:48 PM" under "10:53 PM".
      selector("& th", "& td") { fontVariantNumeric(.tabularNums) }
      selector("& .table-table-borders-vertical th", "& .table-table-borders-vertical td") {
        borderInlineStart(borderWidthBase, .solid, borderColorSubtle)
      }
      descendant(".table-selection-container") {
        display(.flex)
        alignItems(.center)
        justifyContent(.center)
      }
      selector(".table-selection-container input", ".table-selection-container label", ".table-selection-container button") { cursor(.pointer).important() }
      // The handle lies wholly inside its own heading, its line on the
      // heading's edge and its grip before it. Each heading is sticky, so each
      // stacks on its own and the next one is drawn over anything this one
      // puts past its edge: a grip that straddled the edge lost its outer
      // half to the next heading, and a press on the line itself went there.
      descendant(".table-resizer") {
        position(.absolute)
        top(spacing8)
        insetInlineEnd(0)
        bottom(spacing8)
        width(px(1))
        paddingTop(0)
        paddingBottom(0)
        paddingInlineStart(spacing16)
        paddingInlineEnd(0)
        boxSizing(.contentBox).important()
        cursor(.colResize)
        touchAction(.none)
        zIndex(10)
        userSelect(.none)
        backgroundColor(borderColorBase)
        backgroundClip(.contentBox).important()
        transition(transitionPropertyBase, transitionDurationBase, transitionTimingFunctionSystem)
        pseudoClass(.hover) {
          backgroundColor(borderColorInteractiveHover)
          opacity(1)
        }
        pseudoClass(.focus) {
          outline(.none)
        }
        pseudoClass(.focusVisible) {
          width(px(2))
          backgroundColor(borderColorBlueFocus).important()
          outline(borderWidthThick, .solid, borderColorBlueFocus)
          outlineOffset(px(-2))
          borderRadius(borderRadiusBase)
          opacity(1).important()
        }
        selector("&.resizing", "&[data-resizing='true']") {
          backgroundColor(borderColorInteractiveActive).important()
          opacity(1).important()
        }
      }
      descendant(".table-footer") {
        padding(spacing12)
        marginBlockStart(spacing8)
      }
      descendant(".table-sort-label") {
        width(.maxContent).important()
        overflow(.visible).important()
        textOverflow(.clip).important()
        whiteSpace(.nowrap).important()
        minWidth(px(0))
        flexGrow(1)
        flexShrink(1)
      }
      descendant(".table-sort-icon") {
        display(.inlineFlex)
        alignItems(.center)
        justifyContent(.center)
        width(fontSizeMedium16)
        height(fontSizeMedium16)
        fontSize(fontSizeMedium16)
        flexShrink(0)
      }
      descendant(".table-sort-button") {
        display(.flex)
        alignItems(.center)
        flexShrink(1)
        gap(spacing8)
        padding(0)
        backgroundColor(backgroundColorTransparent)
        border(.none)
        fontFamily(.inherit)
        fontSize(.inherit)
        fontWeight(.inherit)
        color(colorBase)
        textAlign(.inherit)
        textTransform(.inherit)
        width(.maxContent).important()
        overflow(.visible).important()
        textOverflow(.clip).important()
        whiteSpace(.nowrap)
        cursor(cursorBaseHover)
        minWidth(0)
        transition(transitionPropertyBase, transitionDurationBase, transitionTimingFunctionSystem)
        height(perc(100))
      }
      descendant(".table-header-label") {
        width(.maxContent).important()
        overflow(.visible).important()
        textOverflow(.clip).important()
        whiteSpace(.nowrap).important()
        display(.block)
      }
      descendant(".table-selection-header") {
        width(px(44))
        minWidth(px(44))
        position(.sticky)
        top(0)
        zIndex(zIndexSticky).important()
        backgroundColor(backgroundColorBase).important()
        backgroundColor(backgroundColorNeutralSubtle).important()
      }
      descendant(".table-column-header") {
        position(.sticky)
        top(0)
        zIndex(zIndexSticky).important()
        backgroundColor(backgroundColorBase).important()
        backgroundColor(backgroundColorNeutralSubtle).important()
      }
      // The last column's resize handle sits on its right edge: transparent at
      // rest so no trailing divider sits with nothing after it, yet interactive
      // on hover/drag so the last column can still be expanded horizontally.
      descendant(".table-column-header:nth-last-child(2) .table-resizer") {
        backgroundColor(backgroundColorTransparent)
      }
      descendant(".table-column-header:nth-last-child(2) .table-resizer:hover") {
        backgroundColor(borderColorInteractiveHover)
      }
      selector(
        "& .table-column-header:nth-last-child(2) .table-resizer:focus-visible",
        "& .table-column-header:nth-last-child(2) .table-resizer[data-resizing='true']",
        "& .table-column-header:nth-last-child(2) .table-resizer.resizing"
      ) {
        backgroundColor(borderColorBlueFocus)
      }
      descendant(".table-th-spacer") {
        width(px(16))
        minWidth(px(16))
        position(.sticky)
        top(0)
        zIndex(zIndexSticky).important()
        backgroundColor(backgroundColorNeutralSubtle).important()
        borderInlineEndWidth(px(0))
        padding(px(0))
      }
      // Empty state sits inside `.table-scroll` (column flex with `container-type: inline-size`)
      // as a sticky `100cqi` band so it stays dead-center with zero clipping while any
      // horizontal scrollbar stays cleanly at the bottom of the table frame.
      selector("& .table-empty-state-content") {
        position(.sticky)
        left(px(0))
        width(cqi(100))
        flexShrink(0)
        boxSizing(.borderBox)
        padding(spacing24)
        display(.flex)
        flexDirection(.column)
        gap(spacing8)
        alignItems(.center)
        justifyContent(.center)
        textAlign(.center)
        minHeight(px(128))
        color(colorSubtle)
        fontFamily(typographyFontSans)
        fontSize(fontSizeMedium16)
      }
      // Override the standard 44px body cell cap (`max-height: 44px`) so the
      // native table cell fills the empty table body cleanly.
      selector("& .table-tbody td.table-empty-state") {
        padding(0)
        textAlign(.center)
        verticalAlign(.middle)
        whiteSpace(.normal)
        overflow(.visible)
        color(colorSubtle)
        fontFamily(typographyFontSans)
        fontSize(fontSizeMedium16)
        height(px(128))
        minHeight(px(128))
        maxHeight(.none)
      }
      descendant(".table-empty-row") {
        backgroundColor(backgroundColorBase).important()
      }
      descendant(".table-group-indent") {
        display(.inlineBlock)
        width(spacing24)
      }
      // On coarse/touch pointers, expand the column resizer's invisible hit
      // area to the full 44px header height and up to the 40px touch-target
      // token (capped proportionally on narrow columns and capped at 12px on
      // the 44px selection column so Select All stays cleanly tappable), while
      // keeping the visible 1px bar anchored on the column edge via
      // `background-clip: content-box`.
      media("(pointer: coarse)") {
        descendant(".table-resizer") {
          top(0)
          bottom(0)
          paddingTop(spacing8)
          paddingBottom(spacing8)
          CSS.Property("padding-inline-start", "min(calc(\(minSizeInteractiveTouch.value) - 1px), 35%)")
          paddingInlineEnd(0)
        }
        descendant(".table-selection-header .table-resizer") {
          paddingInlineStart(spacing12)
          paddingInlineEnd(0)
        }
      }
    }
    .style(prefix: false) {
      selector("body[data-table-resizing='true']") { cursor(.colResize) }
    }
  }

  private static func nextInstancePrefix() -> String {
    #if SERVER
      return "tbl-\(UUID().uuidString.prefix(8))"
    #else
      clientIDCounter += 1
      return "tbl-\(intToString(clientIDCounter))"
    #endif
  }

  #if CLIENT
    private static nonisolated(unsafe) var clientIDCounter = 0
  #endif

  /// Each row's stripe, counted over the rows that render open, as the
  /// client counts them: a row a collapsed group hides takes no turn, so the
  /// stripes are right before the client runs.
  private func visibleStripes() -> [Bool] {
    var stripes: [Bool] = []
    var visibleIndex = 0
    for row in data {
      // `if let`, not `!= nil`: an optional String compared with nil pulls
      // in Unicode normalization on the client.
      var isGroupChild = false
      if let _ = row.groupID { isGroupChild = !row.isGroupHeader }
      stripes.append(visibleIndex % 2 == 1)
      if !(isGroupChild || stringContains(row.customClass, "table-row-collapsed")) {
        visibleIndex += 1
      }
    }
    return stripes
  }

  private func buildRowClass(
    isSelected: Bool,
    isGroupHeader: Bool,
    isGroupChild: Bool,
    hasUrl: Bool = false,
    isLast: Bool,
    isEven: Bool,
    isInitiallyCollapsed: Bool,
    customClass: String = ""
  ) -> String {
    var classes = ["table-row"]
    if isSelected { classes.append("table-row-selected") }
    if isGroupHeader { classes.append("table-group-header") }
    if isGroupChild { classes.append("table-group-child table-row-animatable") }
    if hasUrl { classes.append("table-row-link") }
    if isLast { classes.append("table-row-last") }
    classes.append(isEven ? "table-row-even" : "table-row-odd")
    // A row that renders collapsed is also taken out of the layout. The class
    // above only fades and lifts it—it keeps its 44px—so a group rendered
    // shut still pushed the table open by a row per child. With 413 runs under
    // one antiphon that was a thousand pixels of blank table. Expanding removes
    // this class first, then animates.
    if isInitiallyCollapsed { classes.append("table-row-collapsed table-row-hidden") }
    if !stringIsEmpty(customClass) { classes.append(customClass) }
    return stringJoin(classes, separator: " ")
  }

}

#if CLIENT
  import WebAPIs

  public class TableInstance: @unchecked Sendable {
    public static func updateZebraStriping(for table: DOM.Element) {
      let rows = table.querySelectorAll(".table-tbody > tr").filter { $0.closest(".table-view")?.id == table.id }
      var visibleIndex = 0
      for row in rows {
        let isCollapsed = row.classList.contains("table-row-hidden")
        if isCollapsed {
          continue
        }
        if visibleIndex % 2 == 1 {
          _ = row.classList.add("table-row-even")
          _ = row.classList.remove("table-row-odd")
        } else {
          _ = row.classList.add("table-row-odd")
          _ = row.classList.remove("table-row-even")
        }
        visibleIndex += 1
      }
    }

    private var table: DOM.Element
    public var isAttached: Bool { document.body.contains(table) }
    func matches(_ element: DOM.Element) -> Bool { table.id == element.id }
    private var wrapper: DOM.Element
    private var tableTable: DOM.Element
    private var columnHeaders: [DOM.Element] {
      Array(tableTable.querySelectorAll(":scope > thead > tr > th"))
    }

    // A nested table hydrates independently, even when column or group IDs coincide.
    private func owned(_ selector: String, in root: DOM.Element? = nil) -> [DOM.Element] {
      (root ?? table).querySelectorAll(selector).filter { $0.closest(".table-view")?.id == table.id }
    }

    private var selectAllCheckbox: DOM.Element?
    private var rowInputs: [DOM.Element] = []
    private var sortButtons: [DOM.Element] = []
    private var groupHeaders: [DOM.Element] = []
    private var ownedClientPagers: [DOM.Element] = []
    private var ownedClientInfoEls: [DOM.Element] = []
    private var hasOwnedClientPager: Bool = false
    private var paginationPrevBtns: [DOM.Element] = []
    private var paginationNextBtns: [DOM.Element] = []
    private var paginationPageInputs: [DOM.Element] = []
    private var selectedRows: [String] = []
    private var expandedGroups: [String] = []
    private var collapsedGroups: [String] = []
    private var expandedSubrowGroups: [String] = []
    private var groupTimers: [(key: String, timer: Int32)] = []
    private var subrowTimers: [(key: String, timer: Int32)] = []

    private func cancelTimer(for key: String, in list: inout [(key: String, timer: Int32)]) {
      for entry in list where stringEquals(entry.key, key) {
        window.clearTimeout(entry.timer)
      }
      list.removeAll { stringEquals($0.key, key) }
    }

    private func setTimer(_ timer: Int32, for key: String, in list: inout [(key: String, timer: Int32)]) {
      cancelTimer(for: key, in: &list)
      list.append((key: key, timer: timer))
    }
    private var currentSort: (columnID: String, direction: String)?
    private var currentPage: Int = 1
    private var selectionMode: String = ""
    private var activeResizer: DOM.Element?
    private var activeColumnID: String = ""
    private var activeIsPointerDrag: Bool = false
    private var activePointerID: Int = -1
    private var startX: Double = 0
    private var startWidth: Double = 0
    private var startSpacerWidth: Double = 0

    /// The column a header cell heads, by the id its column was declared
    /// with: the cells carry no element ids, so two tables on a page never
    /// share one.
    private func columnKey(_ header: DOM.Element) -> String {
      header.getAttribute(data("table-column-id")) ?? ""
    }
    private var targetTh: DOM.Element?
    private var moveListenerID: Int32 = -1
    private var upListenerID: Int32 = -1
    private var cancelListenerID: Int32 = -1
    private var blurListenerID: Int32 = -1
    private struct WidthPair {
      let key: String
      var value: Double
    }

    private var startWidths: [WidthPair] = []
    private var dragFloor: Double = TableResizerLogic.defaultMinimumWidth
    private var hasDragged: Bool = false

    private func getStartWidth(for key: String) -> Double? {
      for pair in startWidths {
        if stringEquals(pair.key, key) {
          return pair.value
        }
      }
      return nil
    }

    private func setStartWidth(for key: String, value: Double) {
      for i in 0..<startWidths.count {
        if stringEquals(startWidths[i].key, key) {
          startWidths[i].value = value
          return
        }
      }
      startWidths.append(WidthPair(key: key, value: value))
    }

    private func setColumnWidth(for header: DOM.Element, width: Double) {
      let maxBound = Int(TableResizerLogic.maximumWidth)
      let roundedInt = min(max(1, Int(ceil(width))), maxBound)
      let rounded = intToString(roundedInt)
      if let resizer = header.querySelector(".table-resizer") {
        _ = resizer.setAttribute("aria-valuemax", intToString(maxBound))
        if let existingMin = resizer.getAttribute("aria-valuemin").flatMap({ parseInt($0) }),
          existingMin > roundedInt
        {
          _ = resizer.setAttribute("aria-valuemin", rounded)
        }
        _ = resizer.setAttribute("aria-valuenow", rounded)
      }
      guard let columnID = header.getAttribute(data("table-column-id")) else { return }
      var column: DOM.Element?
      for candidate in tableTable.querySelectorAll(":scope > colgroup > col[data-table-column-id]") {
        if let candidateID = candidate.getAttribute(data("table-column-id")), stringEquals(candidateID, columnID) {
          column = candidate
          break
        }
      }
      if column == nil && stringEquals(columnID, "selection") {
        column = tableTable.querySelector(":scope > colgroup > col.table-col-selection")
      }
      guard let column else { return }
      column.setAttribute("width", rounded)
    }

    private func setTableWidth(_ width: Double) {
      tableTable.setAttribute("width", intToString(Int(ceil(width))))
      EdgeFadeViewHydration.scheduleRefresh()
    }

    private func ownedResizer(for event: Event) -> DOM.Element? {
      guard let resizer = event.target?.closest(".table-resizer") else { return nil }
      guard resizer.closest(".table-view")?.id == self.table.id else { return nil }
      return resizer
    }

    private func findHeader(columnID: String) -> DOM.Element? {
      guard !stringIsEmpty(columnID) else { return nil }
      for header in columnHeaders {
        if stringEquals(columnKey(header), columnID) {
          return header
        }
      }
      return nil
    }

    private func initialDeclaredMinimumWidth(for th: DOM.Element) -> Double {
      if stringEquals(columnKey(th), "selection") {
        return TableResizerLogic.selectionMinimumWidth
      }
      var base = TableResizerLogic.defaultMinimumWidth
      let declaredWidthAttr = th.getAttribute(data("width")) ?? ""
      if stringEndsWith(declaredWidthAttr, "px"),
        let parsed = parseDouble(stringRemoveSuffix(declaredWidthAttr, "px")),
        parsed > 0,
        parsed < base
      {
        base = ceil(parsed)
      }
      if let resizer = th.querySelector(".table-resizer"),
        let minAttr = resizer.getAttribute("aria-valuemin"),
        let parsedMin = parseDouble(minAttr),
        parsedMin > 0,
        parsedMin < base
      {
        base = ceil(parsedMin)
      }
      return base
    }

    private func columnMinimumWidth(for th: DOM.Element) -> Double {
      var floor = initialDeclaredMinimumWidth(for: th)
      let headerWidth = ceil(measureCellContent(th))
      if headerWidth > floor { floor = headerWidth }
      let cssMinWidth = window.getComputedStyle(th).getPropertyValue("min-width")
      if stringEndsWith(cssMinWidth, "px"),
        let parsed = parseDouble(stringRemoveSuffix(cssMinWidth, "px")),
        ceil(parsed) > floor
      {
        floor = ceil(parsed)
      }
      return floor
    }

    private func syncResizerAria() {
      let headers = columnHeaders
        .filter { !$0.classList.contains("table-th-spacer") }
      var entries: [(resizer: DOM.Element, header: DOM.Element)] = []
      for header in headers {
        if let resizer = header.querySelector(".table-resizer") {
          entries.append((resizer: resizer, header: header))
        }
      }
      guard !entries.isEmpty else { return }
      var widths: [Double] = []
      widths.reserveCapacity(entries.count)
      for entry in entries {
        widths.append(Double(entry.header.getBoundingClientRect()?.width ?? 0))
      }
      let maxBound = Int(TableResizerLogic.maximumWidth)
      let maxStr = intToString(maxBound)
      for (index, entry) in entries.enumerated() {
        let resizer = entry.resizer
        _ = resizer.setAttribute("aria-valuemax", maxStr)
        let measured = widths[index] > 0 ? Int(ceil(widths[index])) : nil
        let existingMin = resizer.getAttribute("aria-valuemin").flatMap { parseInt($0) }
        let defaultMin = Int(ceil(initialDeclaredMinimumWidth(for: entry.header)))
        var minVal = existingMin ?? defaultMin
        if minVal < 1 { minVal = defaultMin }
        if let w = measured, w < minVal {
          minVal = w
        }
        if minVal > maxBound { minVal = maxBound }
        _ = resizer.setAttribute("aria-valuemin", intToString(minVal))
        if let w = measured {
          let clampedNow = min(max(w, minVal), maxBound)
          _ = resizer.setAttribute("aria-valuenow", intToString(clampedNow))
        } else if let existingNow = resizer.getAttribute("aria-valuenow").flatMap({ parseInt($0) }) {
          let clampedNow = min(max(existingNow, minVal), maxBound)
          _ = resizer.setAttribute("aria-valuenow", intToString(clampedNow))
        }
      }
    }

    private func applyResizedWidths(
      activeHeader: DOM.Element,
      newWidth: Double,
      minWidth: Double?,
      useStartWidths: Bool
    ) {
      let headers = columnHeaders.filter {
        !$0.classList.contains("table-th-spacer")
      }
      let activeID = columnKey(activeHeader)
      var resolvedWidths: [Double] = []
      resolvedWidths.reserveCapacity(headers.count)
      for header in headers {
        let headerID = columnKey(header)
        if !stringIsEmpty(headerID) && stringEquals(headerID, activeID) {
          resolvedWidths.append(newWidth)
        } else if useStartWidths, let saved = getStartWidth(for: headerID) {
          resolvedWidths.append(saved)
        } else {
          resolvedWidths.append(Double(header.getBoundingClientRect()?.width ?? 100.0))
        }
      }
      let spacerWidth: Double
      if useStartWidths {
        spacerWidth = startSpacerWidth
      } else {
        spacerWidth = Double(
          tableTable.querySelector(":scope > thead > tr > th.table-th-spacer")?.getBoundingClientRect()?.width ?? 0
        )
      }
      tableTable.setAttribute(data("manually-resized"), "true")
      var total: Double = 0
      for (index, header) in headers.enumerated() {
        let w = resolvedWidths[index]
        setColumnWidth(for: header, width: w)
        total += ceil(w)
      }
      if let resizer = activeHeader.querySelector(".table-resizer") {
        let maxBound = Int(TableResizerLogic.maximumWidth)
        let nowVal = min(max(1, Int(ceil(newWidth))), maxBound)
        let resolvedMin: Int
        if let minWidth {
          resolvedMin = min(max(1, Int(ceil(minWidth))), nowVal)
        } else if let existingMin = resizer.getAttribute("aria-valuemin").flatMap({ parseInt($0) }) {
          resolvedMin = min(max(1, existingMin), nowVal)
        } else {
          resolvedMin = min(Int(TableResizerLogic.defaultMinimumWidth), nowVal)
        }
        _ = resizer.setAttribute("aria-valuemin", intToString(resolvedMin))
        _ = resizer.setAttribute("aria-valuenow", intToString(nowVal))
        _ = resizer.setAttribute("aria-valuemax", intToString(maxBound))
      }
      setTableWidth(total + ceil(spacerWidth))
    }

    /// Whether the column `header` heads is as wide as its heading: its
    /// values never widen it.
    private func fitsHeader(_ header: DOM.Element) -> Bool {
      stringEquals(header.getAttribute(data("fits-header")) ?? "", "true")
    }

    private func measureCellContent(_ cell: DOM.Element) -> Double {
      let tag = cell.tagName
      let tempCell = document.createElement(tag)
      tempCell.className = "\(cell.className) table-measure-cell"
      tempCell.innerHTML = cell.innerHTML

      // Strip all id attributes (and name from inputs) inside tempCell so cloned
      // elements never collide with live DOM IDs or deselect live radio groups.
      for el in tempCell.querySelectorAll("[id]") {
        el.removeAttribute("id")
      }
      let inputs = tempCell.querySelectorAll("input")
      for input in inputs {
        input.removeAttribute("name")
      }

      var replacedSortButton: DOM.Element?
      var divReplacement: DOM.Element?
      // Convert the <button> element inside the cloned cell to a plain <div> during measurement.
      // This completely bypasses WebKit's ancient, restrictive layout constraints and user-agent stylesheets
      // applied to `<button>` controls (especially when positioned inside off-screen table cells).
      if let sortButton = tempCell.querySelector(".table-sort-button") {
        let replacement = document.createElement(.div)
        replacement.className = "\(sortButton.className) table-measure-sort-button"
        replacement.innerHTML = sortButton.innerHTML

        if let parent = sortButton.parentElement {
          parent.insertBefore(replacement, sortButton)
          sortButton.remove()
          replacedSortButton = sortButton
          divReplacement = replacement
        }
      }

      // Create a hidden measuring table hierarchy that matches the cascade classes
      // of the source table to inherit all typography and padding rules perfectly.
      let measureDiv = document.createElement(.div)
      measureDiv.className = "\(table.className) table-measure-root"

      let tempTable = document.createElement(.table)
      tempTable.className = "\(tableTable.className) table-measure-table"

      let tempSection: DOM.Element
      if stringEquals(tag, "th") || stringEquals(tag, "TH") {
        tempSection = document.createElement("thead")
        if let liveThead = table.querySelector("thead") {
          tempSection.className = liveThead.className
        }
      } else {
        tempSection = document.createElement(.tbody)
        if let liveTbody = table.querySelector(".table-tbody") {
          tempSection.className = liveTbody.className
        }
      }

      let tempTr = document.createElement(.tr)
      if let liveTr = cell.parentElement {
        tempTr.className = liveTr.className
      }

      tempTr.appendChild(tempCell)
      tempSection.appendChild(tempTr)
      tempTable.appendChild(tempSection)
      measureDiv.appendChild(tempTable)

      let parent = table.parentElement ?? document.body
      parent.appendChild(measureDiv)
      let width = tempCell.getBoundingClientRect()?.width ?? 0
      measureDiv.remove()
      replacedSortButton?.forgetIfDetached()
      divReplacement?.forgetIfDetached()
      tempCell.forgetIfDetached()
      tempTr.forgetIfDetached()
      tempSection.forgetIfDetached()
      tempTable.forgetIfDetached()
      measureDiv.forgetIfDetached()

      return width
    }

    /// Column widths begin with their server-provided values, but a heading is
    /// never expendable metadata. Grow a column when its heading needs more
    /// room; body values may still truncate inside that established geometry.
    /// Measures all headers in one offscreen container so initial hydration
    /// incurs a single layout pass rather than O(N) synchronous reflows.
    private func fitHeaderLabels() {
      guard let tableWidth = self.table.getBoundingClientRect()?.width, tableWidth > 0 else { return }
      let headers = columnHeaders
        .filter { !$0.classList.contains("table-th-spacer") }
      guard !headers.isEmpty else { return }

      var currentWidths: [Double] = []
      currentWidths.reserveCapacity(headers.count)
      for header in headers {
        currentWidths.append(Double(header.getBoundingClientRect()?.width ?? 0))
      }

      let measureDiv = document.createElement(.div)
      measureDiv.className = "\(table.className) table-measure-root"
      let tempTable = document.createElement(.table)
      tempTable.className = "\(tableTable.className) table-measure-table"
      let tempThead = document.createElement("thead")
      if let liveThead = table.querySelector("thead") {
        tempThead.className = liveThead.className
      }
      let tempTr = document.createElement(.tr)
      if let liveTr = headers[0].parentElement {
        tempTr.className = liveTr.className
      }

      var tempCells: [DOM.Element] = []
      var detachList: [DOM.Element] = []
      tempCells.reserveCapacity(headers.count)
      for header in headers {
        let tempCell = document.createElement(header.tagName)
        tempCell.className = "\(header.className) table-measure-cell"
        tempCell.innerHTML = header.innerHTML
        for el in tempCell.querySelectorAll("[id]") { el.removeAttribute("id") }
        for input in tempCell.querySelectorAll("input") { input.removeAttribute("name") }
        if let sortButton = tempCell.querySelector(".table-sort-button") {
          let replacement = document.createElement(.div)
          replacement.className = "\(sortButton.className) table-measure-sort-button"
          replacement.innerHTML = sortButton.innerHTML
          if let parent = sortButton.parentElement {
            parent.insertBefore(replacement, sortButton)
            sortButton.remove()
            detachList.append(sortButton)
            detachList.append(replacement)
          }
        }
        tempTr.appendChild(tempCell)
        tempCells.append(tempCell)
      }

      tempThead.appendChild(tempTr)
      tempTable.appendChild(tempThead)
      measureDiv.appendChild(tempTable)

      let parent = table.parentElement ?? document.body
      parent.appendChild(measureDiv)
      var measuredWidths: [Double] = []
      measuredWidths.reserveCapacity(tempCells.count)
      for tempCell in tempCells {
        measuredWidths.append(Double(tempCell.getBoundingClientRect()?.width ?? 0))
      }
      measureDiv.remove()
      for node in detachList { node.forgetIfDetached() }
      for node in tempCells { node.forgetIfDetached() }
      tempTr.forgetIfDetached()
      tempThead.forgetIfDetached()
      tempTable.forgetIfDetached()
      measureDiv.forgetIfDetached()

      var anyHeaderChanged = false
      var total: Double = 0
      var fittedWidths: [Double] = []
      fittedWidths.reserveCapacity(headers.count)
      for (index, header) in headers.enumerated() {
        let shouldFit = fitsHeader(header)
        let grows = measuredWidths[index] > currentWidths[index] + 0.5
        if shouldFit || grows { anyHeaderChanged = true }
        let fittedWidth = shouldFit ? measuredWidths[index] : max(currentWidths[index], measuredWidths[index])
        fittedWidths.append(fittedWidth)
        total += ceil(fittedWidth)
      }
      // Populate initial resizer ARIA bounds on headers whose width was not
      // known at SSR time without triggering an extra layout pass.
      let maxBound = Int(TableResizerLogic.maximumWidth)
      let maxStr = intToString(maxBound)
      for (index, header) in headers.enumerated() where currentWidths[index] > 0 {
        if let resizer = header.querySelector(".table-resizer") {
          _ = resizer.setAttribute("aria-valuemax", maxStr)
          let measured = min(max(1, Int(ceil(currentWidths[index]))), maxBound)
          if let existingMin = resizer.getAttribute("aria-valuemin").flatMap({ parseInt($0) }),
            existingMin > measured
          {
            _ = resizer.setAttribute("aria-valuemin", intToString(measured))
          }
          if !resizer.hasAttribute("aria-valuenow") {
            _ = resizer.setAttribute("aria-valuenow", intToString(measured))
          }
        }
      }
      // Leave fluid tables untouched when every header already fits; freezing
      // fractional widths with `ceil()` plus the 16px trailing spacer overflows
      // the scroll container by ~1–2px and forces horizontal/vertical bars.
      guard anyHeaderChanged else { return }
      for (index, header) in headers.enumerated() {
        setColumnWidth(for: header, width: fittedWidths[index])
      }
      let spacerWidth = Double(tableTable.querySelector(":scope > thead > tr > th.table-th-spacer")?.getBoundingClientRect()?.width ?? 0)
      setTableWidth(total + ceil(spacerWidth))
    }

    private func readInitialGroupCollapsed(_ header: DOM.Element) -> Bool {
      if let toggle = owned(".table-group-toggle", in: header).first,
        let ariaExpanded = toggle.getAttribute("aria-expanded")
      {
        return !stringEquals(ariaExpanded, "true")
      }
      if let rightDownChevron = header.querySelector("[data-expanded]") {
        return !stringEquals(rightDownChevron.getAttribute(data("expanded")) ?? "true", "true")
      }
      return true
    }

    private func refreshHeaderAndPagerControls() {
      selectAllCheckbox = owned("input[name='select-all']").first
      sortButtons = owned(".table-sort-button")

      let isPaginated = stringEquals(table.getAttribute(data("paginate")) ?? "false", "true")
      let isServerPaginated = stringEquals(table.getAttribute(data("paginate-server")) ?? "false", "true")
      ownedClientPagers = []
      ownedClientInfoEls = []
      paginationPrevBtns = []
      paginationNextBtns = []
      paginationPageInputs = []

      if isPaginated && !isServerPaginated {
        for pager in table.querySelectorAll(".pagination-view[data-pager-kind='table-client']") {
          let pagerKind = pager.getAttribute(data("pager-kind")) ?? ""
          guard TableView.ownsClientPager(
            tablePaginates: isPaginated,
            tableIsServerPaginated: isServerPaginated,
            pagerKind: pagerKind,
            closestTableID: pager.closest(".table-view")?.id,
            owningTableID: self.table.id
          ) else { continue }
          ownedClientPagers.append(pager)
          for btn in pager.querySelectorAll(".pagination-prev") {
            paginationPrevBtns.append(btn)
          }
          for btn in pager.querySelectorAll(".pagination-next") {
            paginationNextBtns.append(btn)
          }
          for input in pager.querySelectorAll(".page-box") {
            paginationPageInputs.append(input)
          }
          if let footer = pager.closest(".pagination-footer-view"),
            footer.closest(".table-view")?.id == self.table.id,
            let info = footer.querySelector(".pagination-info")
          {
            ownedClientInfoEls.append(info)
          }
        }
      }
      hasOwnedClientPager = !ownedClientPagers.isEmpty
    }

    private func bindHeaderAndPagerControls() {
      // Select all checkbox (only for multiple selection mode)
      if stringEquals(selectionMode, "multiple"),
        let selectAll = selectAllCheckbox,
        !stringEquals(selectAll.getAttribute(data("table-control-bound")) ?? "", "true")
      {
        selectAll.setAttribute(data("table-control-bound"), "true")
        _ = selectAll.addEventListener(.change) { [self] _ in
          self.toggleSelectAll()
        }
      }

      // Sort buttons
      for button in sortButtons {
        guard !stringEquals(button.getAttribute(data("table-control-bound")) ?? "", "true") else { continue }
        button.setAttribute(data("table-control-bound"), "true")
        _ = button.addEventListener(.click) { [self] _ in
          // A server-sorted table: the server rendered the header's link,
          // path and query in force included.
          // A list counting the reader's days sorts with their zone.
          let sortURL = ViewerZone.zonedIfCounting(button.getAttribute(data("sort-url")) ?? "")
          if !stringIsEmpty(sortURL) {
            guard LinkView.isSafeURL(sortURL) else { return }
            // In a fragment host (a dialog's table), into the host.
            if let host = button.closest("[data-fragment-host-view]") {
              FragmentHostView.load(host, url: sortURL)
            } else {
              window.location.href = sortURL
            }
            return
          }
          guard let columnID = button.getAttribute(data("column-id")) else { return }
          self.toggleSort(columnID: columnID)
        }
      }

      if hasOwnedClientPager {
        // Pagination buttons (strictly scoped to owned [data-pager-kind='table-client'])
        for prevBtn in paginationPrevBtns {
          guard !stringEquals(prevBtn.getAttribute(data("table-control-bound")) ?? "", "true") else { continue }
          prevBtn.setAttribute(data("table-control-bound"), "true")
          _ = prevBtn.addEventListener(.click) { [self] (event: Event) in
            event.preventDefault()
            self.goToPage(self.currentPage - 1)
          }
        }

        for nextBtn in paginationNextBtns {
          guard !stringEquals(nextBtn.getAttribute(data("table-control-bound")) ?? "", "true") else { continue }
          nextBtn.setAttribute(data("table-control-bound"), "true")
          _ = nextBtn.addEventListener(.click) { [self] (event: Event) in
            event.preventDefault()
            self.goToPage(self.currentPage + 1)
          }
        }

        for pageInput in paginationPageInputs {
          guard !stringEquals(pageInput.getAttribute(data("table-control-bound")) ?? "", "true") else { continue }
          pageInput.setAttribute(data("table-control-bound"), "true")
          _ = pageInput.addEventListener(.change) { [self] _ in
            guard let input = pageInput as? HTML.HTMLInputElement else { return }
            self.commitPageInput(input)
          }
          _ = pageInput.addEventListener(.blur) { [self] _ in
            guard let input = pageInput as? HTML.HTMLInputElement else { return }
            self.commitPageInput(input)
          }
          _ = pageInput.addEventListener(.keydown) { [self] (event: Event) in
            if stringEquals(event.key, "ArrowUp") {
              event.preventDefault()
              guard let input = pageInput as? HTML.HTMLInputElement else { return }
              let maxVal = self.paginationMetrics().maxPage
              let cur = PaginationView.resolvePageInput(
                input.value, currentPage: self.currentPage, totalPages: maxVal)
              let next = cur < maxVal ? cur + 1 : maxVal
              input.value = intToString(next)
              return
            }
            if stringEquals(event.key, "ArrowDown") {
              event.preventDefault()
              guard let input = pageInput as? HTML.HTMLInputElement else { return }
              let maxVal = self.paginationMetrics().maxPage
              let cur = PaginationView.resolvePageInput(
                input.value, currentPage: self.currentPage, totalPages: maxVal)
              let next = cur > 1 ? cur - 1 : 1
              input.value = intToString(next)
              return
            }
            if stringEquals(event.key, "Enter") {
              event.preventDefault()
              guard let input = pageInput as? HTML.HTMLInputElement else { return }
              self.commitPageInput(input)
            }
          }
        }
      }
    }

    public init(table: DOM.Element) {
      self.table = table
      self.wrapper = table.parentElement ?? table
      self.tableTable = table.querySelector(".table-table") ?? table

      // Get selection mode and current page from data attributes
      if let mode = table.getAttribute(data("selection-mode")) {
        selectionMode = mode
      }
      if let pageAttr = table.getAttribute(data("current-page")), let p = parseInt(pageAttr) {
        currentPage = max(1, p)
      }

      groupHeaders = owned(".table-group-header")

      // Partition initial group headers into expanded vs collapsed sets by stable group ID
      for header in groupHeaders {
        if let groupID = header.getAttribute(data("group-id")), !stringIsEmpty(groupID) {
          if readInitialGroupCollapsed(header) {
            if !collapsedGroups.contains(where: { stringEquals($0, groupID) }) {
              collapsedGroups.append(groupID)
            }
          } else if !expandedGroups.contains(where: { stringEquals($0, groupID) }) {
            expandedGroups.append(groupID)
          }
        }
      }

      // Hydrate all animated chevrons
      AnimatedUpDownChevronFactory.hydrateAll(in: table)

      let isServerPaginated = stringEquals(table.getAttribute(data("paginate-server")) ?? "false", "true")
      refreshHeaderAndPagerControls()

      let sortColumn = table.getAttribute(data("sort-column")) ?? ""
      let sortOrder = table.getAttribute(data("sort-order")) ?? ""
      fitHeaderLabels()
      bindEvents()
      refreshRows(reapplyDisclosure: false)

      if !isServerPaginated {
        if !stringIsEmpty(sortColumn) && !stringIsEmpty(sortOrder) {
          applySort(columnID: sortColumn, direction: sortOrder, initial: true)
        }
        if hasOwnedClientPager {
          self.goToPage(currentPage, emitEvent: false)
        }
      }
    }

    private func bindEvents() {
      // Column resizing delegated on the stable table root so morphed or newly
      // inserted `.table-resizer` nodes stay interactive without rebinding.
      _ = table.addEventListener(.pointerdown) { [self] event in
        guard event.button == 0 else { return }
        guard let resizer = self.ownedResizer(for: event) else { return }
        self.initResize(event, resizer: resizer, isPointer: true)
      }
      _ = table.addEventListener(.mousedown) { [self] event in
        guard event.button == 0 else { return }
        guard let resizer = self.ownedResizer(for: event) else { return }
        if self.activeResizer != nil {
          event.preventDefault()
          return
        }
        self.initResize(event, resizer: resizer, isPointer: false)
      }
      _ = table.addEventListener(.dblclick) { [self] event in
        guard let resizer = self.ownedResizer(for: event) else { return }
        self.snapResize(event, resizer: resizer)
      }
      _ = table.addEventListener(.keydown) { [self] event in
        guard let resizer = self.ownedResizer(for: event) else { return }
        self.handleResizerKeydown(event, resizer: resizer)
      }
      bindHeaderAndPagerControls()
    }

    /// Reconciles an already-hydrated table after an in-place live DOM morph:
    /// refreshes replaced header/pager controls, retains group and subrow
    /// expansion by stable ID while pruning vanished IDs, reapplies disclosure
    /// classes and ARIA state, and re-applies active client pagination.
    func reconcile() {
      if let currentTable = table.querySelector(".table-table") {
        self.tableTable = currentTable
      }
      if let mode = table.getAttribute(data("selection-mode")) {
        selectionMode = mode
      }
      refreshHeaderAndPagerControls()
      bindHeaderAndPagerControls()
      refreshRows(reapplyDisclosure: true)

      let isServerPaginated = stringEquals(table.getAttribute(data("paginate-server")) ?? "false", "true")
      if !isServerPaginated && hasOwnedClientPager {
        self.goToPage(currentPage, emitEvent: false)
      } else {
        TableInstance.updateZebraStriping(for: table)
      }
    }

    /// Binds newly inserted body rows (e.g. after a live-region SSE morph),
    /// optionally reapplies retained disclosure state onto morphed markup,
    /// refreshes cell edge-fades, and reapplies zebra striping idempotently.
    func refreshRows(reapplyDisclosure: Bool = false) {
      if let currentTable = table.querySelector(".table-table") {
        self.tableTable = currentTable
      }
      syncResizerAria()
      rowInputs = owned("input[data-table-row-selection='true'], input[name='row-selection']")
      for input in rowInputs {
        guard !stringEquals(input.getAttribute(data("table-row-bound")) ?? "", "true") else { continue }
        input.setAttribute(data("table-row-bound"), "true")
        _ = input.addEventListener(.change) { [self] _ in
          self.updateRowSelection()
        }
      }
      if reapplyDisclosure {
        syncSelectionState(emitEvent: false)
      }

      AnimatedUpDownChevronFactory.hydrateAll(in: table)

      groupHeaders = owned(".table-group-header")
      var liveGroupIDs: [String] = []
      for header in groupHeaders {
        if let groupID = header.getAttribute(data("group-id")), !stringIsEmpty(groupID) {
          if !liveGroupIDs.contains(where: { stringEquals($0, groupID) }) {
            liveGroupIDs.append(groupID)
          }
          let isTrackedExpanded = expandedGroups.contains(where: { stringEquals($0, groupID) })
          let isTrackedCollapsed = collapsedGroups.contains(where: { stringEquals($0, groupID) })
          if !isTrackedExpanded && !isTrackedCollapsed {
            if readInitialGroupCollapsed(header) {
              collapsedGroups.append(groupID)
            } else {
              expandedGroups.append(groupID)
            }
          }
        }
        if let toggle = owned(".table-group-toggle", in: header).first,
          !stringEquals(toggle.getAttribute(data("table-row-bound")) ?? "", "true")
        {
          toggle.setAttribute(data("table-row-bound"), "true")
          _ = toggle.addEventListener(.click) { [self] _ in
            self.toggleGroup(header)
          }
        }
      }

      // Prune vanished group IDs and their timers
      expandedGroups = expandedGroups.filter { id in
        liveGroupIDs.contains(where: { stringEquals($0, id) })
      }
      collapsedGroups = collapsedGroups.filter { id in
        liveGroupIDs.contains(where: { stringEquals($0, id) })
      }
      var remainingGroupTimers: [(key: String, timer: Int32)] = []
      for entry in groupTimers {
        if liveGroupIDs.contains(where: { stringEquals($0, entry.key) }) {
          remainingGroupTimers.append(entry)
        } else {
          window.clearTimeout(entry.timer)
        }
      }
      groupTimers = remainingGroupTimers

      if reapplyDisclosure {
        let allGroupChildren = owned(".table-group-child[data-group-id], .batch-group-child[data-group-id]")
        for header in groupHeaders {
          guard let groupID = header.getAttribute(data("group-id")), !stringIsEmpty(groupID) else { continue }
          let isExpanded = expandedGroups.contains(where: { stringEquals($0, groupID) })
          cancelTimer(for: groupID, in: &groupTimers)
          if let toggle = owned(".table-group-toggle", in: header).first {
            toggle.setAttribute("aria-expanded", isExpanded ? "true" : "false")
          }
          if let upDownChevron = AnimatedUpDownChevronFactory.from(element: header) {
            upDownChevron.setState(expanded: isExpanded, animated: false)
          } else if let rightDownChevron = header.querySelector("[data-expanded]") {
            rightDownChevron.setAttribute(data("expanded"), isExpanded ? "true" : "false")
          }
          for child in allGroupChildren {
            if let gid = child.getAttribute("data-group-id"), stringEquals(gid, groupID) {
              if isExpanded {
                child.classList.remove("table-row-hidden")
                child.classList.remove("table-row-collapsed")
              } else {
                child.classList.add("table-row-collapsed")
                child.classList.add("table-row-hidden")
              }
            }
          }
        }
      }

      var liveSubrowParents: [(id: String, row: DOM.Element)] = []
      for toggle in owned(".lemma-history-toggle, .table-subrow-toggle") {
        guard let row = toggle.closest("tr") else { continue }
        let parentID = subrowGroupID(of: row)
        if let parentID, !stringIsEmpty(parentID) {
          liveSubrowParents.append((id: parentID, row: row))
        }
        guard !stringEquals(toggle.getAttribute(data("table-row-bound")) ?? "", "true") else { continue }
        toggle.setAttribute(data("table-row-bound"), "true")
        if !reapplyDisclosure {
          let expanded = toggle.getAttribute("aria-expanded") ?? toggle.getAttribute(data("expanded")) ?? "false"
          if stringEquals(expanded, "true"), let id = parentID,
            !expandedSubrowGroups.contains(where: { stringEquals($0, id) })
          {
            expandedSubrowGroups.append(id)
          }
        }
        _ = toggle.addEventListener(.click) { [self] _ in
          if let pid = self.subrowGroupID(of: row) {
            self.toggleSubrowGroup(row, parentID: pid)
          }
        }
      }

      if reapplyDisclosure {
        let liveParentIDs = liveSubrowParents.map { $0.id }
        expandedSubrowGroups = expandedSubrowGroups.filter { id in
          liveParentIDs.contains(where: { stringEquals($0, id) })
        }
        var remainingSubrowTimers: [(key: String, timer: Int32)] = []
        for entry in subrowTimers {
          if liveParentIDs.contains(where: { stringEquals($0, entry.key) }) {
            remainingSubrowTimers.append(entry)
          } else {
            window.clearTimeout(entry.timer)
          }
        }
        subrowTimers = remainingSubrowTimers

        let allSubrows = subrows()
        for entry in liveSubrowParents {
          let parentHiddenByGroup = entry.row.classList.contains("table-row-hidden")
          if parentHiddenByGroup {
            expandedSubrowGroups = expandedSubrowGroups.filter { !stringEquals($0, entry.id) }
          }
          let isExpanded = !parentHiddenByGroup
            && expandedSubrowGroups.contains(where: { stringEquals($0, entry.id) })
          cancelTimer(for: entry.id, in: &subrowTimers)
          for subRow in allSubrows {
            if let pid = subrowParentID(of: subRow), stringEquals(pid, entry.id) {
              if isExpanded {
                subRow.classList.remove("table-row-hidden")
                subRow.classList.remove("table-row-collapsed")
              } else {
                subRow.classList.add("table-row-collapsed")
                subRow.classList.add("table-row-hidden")
              }
            }
          }
          let historyChevronID = "lemma-history-\(entry.id)-chevron"
          let subrowChevronID = "subrow-toggle-\(entry.id)-chevron"
          for candidate in owned("[id], .lemma-history-toggle, .table-subrow-toggle", in: entry.row) {
            let cid = candidate.getAttribute("id") ?? ""
            let matches = stringEquals(cid, historyChevronID) || stringEquals(cid, subrowChevronID)
              || candidate.classList.contains("lemma-history-toggle")
              || candidate.classList.contains("table-subrow-toggle")
            if matches {
              candidate.setAttribute(data("expanded"), isExpanded)
              if candidate.hasAttribute("aria-expanded") { candidate.setAttribute(.ariaExpanded, isExpanded) }
              break
            }
          }
        }
      }

      let linkRows = owned("tr[data-url]:not([data-url=''])")
      for row in linkRows {
        guard !stringEquals(row.getAttribute(data("table-row-bound")) ?? "", "true") else { continue }
        row.setAttribute(data("table-row-bound"), "true")
        _ = row.addEventListener(.click) { (event: Event) in
          guard event.target?.closest("tr")?.id == row.id else { return }
          if event.metaKey || event.ctrlKey || event.shiftKey || event.altKey || event.button != 0 { return }
          if let target = event.target,
            target.closest(
              "a, button, input, label, select, textarea, .table-selection-container, .animated-right-down-chevron-view, .animated-chevron-container"
            ) != nil
          {
            return
          }
          guard let url = row.getAttribute(data("url")), LinkView.isSafeURL(url) else { return }
          location.href = url
        }
      }

      let pageCells = owned(
        ".table-tbody td > div:not(.table-resizer):not(.table-selection-container):not(.table-empty-state-content):not([data-edge-fade-view]), .table-tbody td > span:not(.table-group-indent):not([data-edge-fade-view])")
      for box in pageCells {
        _ = box.setAttribute(data("edge-fade-view"), "expand")
      }
      EdgeFadeViewHydration.scheduleRefresh()
      if !reapplyDisclosure {
        TableInstance.updateZebraStriping(for: table)
      }
    }

    private func initResize(_ event: Event, resizer: DOM.Element, isPointer: Bool) {
      if activeResizer != nil {
        stopResize()
      }
      guard let th = resizer.closest("th") ?? resizer.parentElement else { return }
      activeResizer = resizer
      targetTh = th
      activeColumnID = columnKey(th)
      activeIsPointerDrag = isPointer
      activePointerID = isPointer ? event.pointerId : -1
      startX = event.clientX
      hasDragged = false
      let currentRect = th.getBoundingClientRect()
      startWidth = Double(currentRect?.width ?? 0)
      startSpacerWidth = Double(
        tableTable.querySelector(":scope > thead > tr > th.table-th-spacer")?.getBoundingClientRect()?.width ?? 0
      )

      th.setAttribute(data("original-width"), intToString(Int(startWidth)))

      // Snapshot the starting width of EVERY header in the table to avoid reading
      // getBoundingClientRect() during pointer moves, preventing layout thrashing and width trading.
      startWidths.removeAll()
      let headers = columnHeaders
      for header in headers {
        let id = columnKey(header)
        if !stringIsEmpty(id) {
          setStartWidth(for: id, value: Double(header.getBoundingClientRect()?.width ?? 0))
        }
      }

      dragFloor = columnMinimumWidth(for: th)
      let maxBound = Int(TableResizerLogic.maximumWidth)
      let startInt = startWidth > 0 ? min(max(1, Int(ceil(startWidth))), maxBound) : nil
      let initialMin = startInt.map { min(max(1, Int(ceil(dragFloor))), $0) } ?? max(1, Int(ceil(dragFloor)))
      _ = resizer.setAttribute("aria-valuemin", intToString(initialMin))
      if let startInt {
        _ = resizer.setAttribute("aria-valuenow", intToString(startInt))
      }
      _ = resizer.setAttribute("aria-valuemax", intToString(maxBound))

      resizer.classList.add("resizing")
      _ = resizer.setAttribute(data("resizing"), "true")
      document.body.setAttribute(data("table-resizing"), true)
      if isPointer && activePointerID >= 0 {
        resizer.setPointerCapture(activePointerID)
      }

      clearResizeListeners()
      if isPointer {
        moveListenerID = window.addEventListener(.pointermove) { [self] e in self.onPointerResize(e) }
        upListenerID = window.addEventListener(.pointerup) { [self] e in self.stopPointerResize(e) }
        cancelListenerID = window.addEventListener(.pointercancel) { [self] e in self.stopPointerResize(e) }
      } else {
        moveListenerID = window.addEventListener(.mousemove) { [self] e in self.onResize(e) }
        upListenerID = window.addEventListener(.mouseup) { [self] _ in self.stopResize() }
      }
      blurListenerID = window.addEventListener(.blur) { [self] _ in self.stopResize() }

      // Prevent text selection during drag
      event.preventDefault()
    }

    private func onPointerResize(_ event: Event) {
      if activePointerID >= 0 && event.pointerId >= 0 && event.pointerId != activePointerID { return }
      onResize(event)
    }

    private func stopPointerResize(_ event: Event) {
      if activePointerID >= 0 && event.pointerId >= 0 && event.pointerId != activePointerID { return }
      stopResize()
    }

    private func onResize(_ event: Event) {
      var resolvedTh: DOM.Element?
      if let existing = targetTh, existing.isConnected {
        resolvedTh = existing
      } else if let refound = findHeader(columnID: activeColumnID) {
        targetTh = refound
        if let resizer = refound.querySelector(".table-resizer") {
          activeResizer = resizer
          resizer.classList.add("resizing")
          _ = resizer.setAttribute(data("resizing"), "true")
        }
        resolvedTh = refound
      }
      guard let th = resolvedTh else { return }
      let isRTL = stringEquals(window.getComputedStyle(th).getPropertyValue("direction"), "rtl")
      let delta = isRTL ? (startX - event.clientX) : (event.clientX - startX)
      hasDragged = true
      let newWidth = TableResizerLogic.clampedWidth(startWidth + delta, minWidth: dragFloor, floor: dragFloor)
      applyResizedWidths(activeHeader: th, newWidth: newWidth, minWidth: dragFloor, useStartWidths: true)
    }

    private func handleResizerKeydown(_ event: Event, resizer: DOM.Element) {
      guard let th = resizer.closest("th") ?? resizer.parentElement else { return }
      let isRTL = stringEquals(window.getComputedStyle(th).getPropertyValue("direction"), "rtl")
      guard let action = TableResizerLogic.action(
        key: event.key,
        shiftKey: event.shiftKey,
        ctrlKey: event.ctrlKey,
        metaKey: event.metaKey,
        altKey: event.altKey,
        isRTL: isRTL
      ) else { return }
      event.preventDefault()
      event.stopPropagation()
      switch action {
      case .adjustWidth(let delta):
        let currentWidth = Double(th.getBoundingClientRect()?.width ?? 0)
        let minWidth = columnMinimumWidth(for: th)
        let baseWidth: Double
        if currentWidth > 0 {
          baseWidth = currentWidth
        } else if let attr = resizer.getAttribute("aria-valuenow"), let parsed = parseDouble(attr) {
          baseWidth = parsed
        } else {
          baseWidth = minWidth
        }
        let newWidth = TableResizerLogic.clampedWidth(baseWidth + delta, minWidth: minWidth, floor: minWidth)
        applyResizedWidths(activeHeader: th, newWidth: newWidth, minWidth: minWidth, useStartWidths: false)
      case .autoFit:
        snapResize(event, resizer: resizer)
      }
    }

    private func snapResize(_ event: Event, resizer: DOM.Element) {
      guard let th = resizer.closest("th") ?? resizer.parentElement else { return }
      guard let parentTr = th.parentElement else { return }

      // Determine column index of this header cell
      let headerCells = parentTr.querySelectorAll("th")
      let colIndex = headerCells.firstIndex(where: { stringEquals(columnKey($0), columnKey(th)) }) ?? -1
      guard colIndex >= 0 else { return }

      var maxWidth: Double = 0

      // Measure the header cell's content
      maxWidth = max(maxWidth, measureCellContent(th))

      // Measure body cells at the same column index (only for currently visible rows to prevent hidden content from skewing widths)
      // A column that fits its heading snaps to its heading alone.
      let bodyRows = fitsHeader(th) ? [] : owned(".table-tbody > tr")
      for row in bodyRows {
        if row.querySelector("[colspan]") != nil { continue }
        if let rect = row.getBoundingClientRect(), rect.height > 0 {
          let rowCells = row.querySelectorAll(":scope > td, :scope > th")
          if colIndex < rowCells.count {
            let cell = rowCells[colIndex]
            maxWidth = max(maxWidth, measureCellContent(cell))
          }
        }
      }

      // Snap to the measured content width, rounded up to avoid fractional
      // subpixel truncation. The colgroup owns the resulting width.
      let minWidth = columnMinimumWidth(for: th)
      let clampedWidth = TableResizerLogic.clampedWidth(ceil(maxWidth), minWidth: minWidth, floor: minWidth)
      applyResizedWidths(activeHeader: th, newWidth: clampedWidth, minWidth: minWidth, useStartWidths: false)
    }

    private func clearResizeListeners() {
      if moveListenerID >= 0 {
        window.removeEventListener(activeIsPointerDrag ? .pointermove : .mousemove, moveListenerID)
        moveListenerID = -1
      }
      if upListenerID >= 0 {
        window.removeEventListener(activeIsPointerDrag ? .pointerup : .mouseup, upListenerID)
        upListenerID = -1
      }
      if cancelListenerID >= 0 {
        window.removeEventListener(.pointercancel, cancelListenerID)
        cancelListenerID = -1
      }
      if blurListenerID >= 0 {
        window.removeEventListener(.blur, blurListenerID)
        blurListenerID = -1
      }
    }

    fileprivate func dispose() {
      if activeResizer != nil { stopResize() }
      for entry in groupTimers { window.clearTimeout(entry.timer) }
      for entry in subrowTimers { window.clearTimeout(entry.timer) }
      groupTimers.removeAll()
      subrowTimers.removeAll()
    }

    private func stopResize() {
      if let resizer = activeResizer {
        if activeIsPointerDrag && activePointerID >= 0 && resizer.isConnected {
          resizer.releasePointerCapture(activePointerID)
        }
        resizer.classList.remove("resizing")
        resizer.removeAttribute(data("resizing"))
      }
      if let header = findHeader(columnID: activeColumnID),
        let liveResizer = header.querySelector(".table-resizer")
      {
        liveResizer.classList.remove("resizing")
        liveResizer.removeAttribute(data("resizing"))
      }
      document.body.setAttribute(data("table-resizing"), false)
      clearResizeListeners()
      activeResizer = nil
      targetTh = nil
      activeColumnID = ""
      activePointerID = -1
      activeIsPointerDrag = false
      startWidths.removeAll()
    }

    private func toggleGroup(_ header: DOM.Element) {
      guard let groupID = header.getAttribute(data("group-id")), !stringIsEmpty(groupID) else {
        return
      }

      // Check if currently collapsed
      let isCollapsed = collapsedGroups.contains(where: { stringEquals($0, groupID) })

      if isCollapsed {
        // Expand: move from collapsed to expanded list
        collapsedGroups = collapsedGroups.filter { !stringEquals($0, groupID) }
        if !expandedGroups.contains(where: { stringEquals($0, groupID) }) {
          expandedGroups.append(groupID)
        }
      } else {
        // Collapse: move from expanded to collapsed list
        expandedGroups = expandedGroups.filter { !stringEquals($0, groupID) }
        if !collapsedGroups.contains(where: { stringEquals($0, groupID) }) {
          collapsedGroups.append(groupID)
        }
      }

      // Animate child rows (avoid CSS selector interpolation)
      var matchedChildRows: [DOM.Element] = []
      for candidate in owned(".table-group-child[data-group-id], .batch-group-child[data-group-id]") {
        if let gid = candidate.getAttribute("data-group-id"), stringEquals(gid, groupID) {
          matchedChildRows.append(candidate)
        }
      }
      let childRows = matchedChildRows
      
      cancelTimer(for: groupID, in: &groupTimers)
      if isCollapsed {
        // Expand: show rows first, then let class removal animate slide-in
        for child in childRows {
          child.classList.remove("table-row-hidden")
          child.classList.add("table-row-collapsed")
          _ = child.getBoundingClientRect() // Force layout reflow
        }
        TableInstance.updateZebraStriping(for: self.table)
        let timer = window.setTimeout(20) { [self] in
          self.groupTimers.removeAll { stringEquals($0.key, groupID) }
          guard !self.collapsedGroups.contains(where: { stringEquals($0, groupID) }) else { return }
          for child in childRows {
            child.classList.remove("table-row-collapsed")
          }
        }
        setTimer(timer, for: groupID, in: &groupTimers)
      } else {
        // Collapse: add class to trigger hardware-accelerated fade & slide
        for child in childRows {
          child.classList.add("table-row-collapsed")
          
          // Recursively collapse and hide any nested sub-rows belonging to this child row
          let nestedParentID = subrowGroupID(of: child) ?? child.getAttribute("data-row-id")
          if let childRunID = nestedParentID, !stringIsEmpty(childRunID) {
            cancelTimer(for: childRunID, in: &subrowTimers)
            expandedSubrowGroups = expandedSubrowGroups.filter { !stringEquals($0, childRunID) }
            for subRow in owned("[data-parent-child-run-id], [data-parent-row-id], [data-subrow-parent-id]") {
              let matchesChildRun =
                subRow.getAttribute("data-parent-child-run-id").map { stringEquals($0, childRunID) } ?? false
              let matchesParentRow =
                subRow.getAttribute("data-parent-row-id").map { stringEquals($0, childRunID) } ?? false
              let matchesSubrowParent =
                subRow.getAttribute("data-subrow-parent-id").map { stringEquals($0, childRunID) } ?? false
              if matchesChildRun || matchesParentRow || matchesSubrowParent {
                subRow.classList.add("table-row-collapsed")
                subRow.classList.add("table-row-hidden")
              }
            }
            
            // Reset any rotated chevrons and disclosure toggles inside the child row
            let childChevrons = owned("[data-expanded='true']", in: child)
            for chevron in childChevrons {
              chevron.setAttribute(data("expanded"), "false")
            }
            let childToggles = owned(".table-group-toggle[aria-expanded='true'], .lemma-history-toggle[aria-expanded='true'], .table-subrow-toggle[aria-expanded='true']", in: child)
            for childToggle in childToggles {
              childToggle.setAttribute("aria-expanded", "false")
            }
          }
        }
        
        // After transition completes, hide from layout
        let timer = window.setTimeout(250) { [self] in
          self.groupTimers.removeAll { stringEquals($0.key, groupID) }
          guard self.collapsedGroups.contains(where: { stringEquals($0, groupID) }) else { return }
          for child in childRows {
            if child.classList.contains("table-row-collapsed") {
              child.classList.add("table-row-hidden")
            }
          }
          TableInstance.updateZebraStriping(for: self.table)
        }
        setTimer(timer, for: groupID, in: &groupTimers)
      }

      if let toggle = owned(".table-group-toggle", in: header).first {
        toggle.setAttribute("aria-expanded", isCollapsed ? "true" : "false")
      }
      // Morph / rotate chevrons on header generically (supports both SMIL morph up/down and CSS rotate right/down chevrons)
      if let upDownChevron = AnimatedUpDownChevronFactory.from(element: header) {
        upDownChevron.morph(toExpanded: isCollapsed)
      } else if let rightDownChevron = header.querySelector("[data-expanded]") {
        if isCollapsed {
          rightDownChevron.setAttribute(data("expanded"), "true")
        } else {
          rightDownChevron.setAttribute(data("expanded"), "false")
        }
      }

      // Dispatch group toggle event
      let event = CustomEvent(
        type: "table-group-toggle",
        detail: "\(groupID):\(isCollapsed ? "expanded" : "collapsed")")
      self.table.dispatchEvent(event)
    }

    private func subrowGroupID(of row: DOM.Element) -> String? {
      row.getAttribute("data-run-id") ?? row.getAttribute("data-subrow-id")
    }

    private func subrowParentID(of row: DOM.Element) -> String? {
      row.getAttribute("data-parent-child-run-id") ?? row.getAttribute("data-subrow-parent-id")
    }

    private func subrows() -> [DOM.Element] {
      owned(".lemma-history-sub-row, .table-sub-row")
    }

    private func toggleSubrowGroup(_ parentRow: DOM.Element, parentID: String) {
      let isExpanded = expandedSubrowGroups.contains(where: { stringEquals($0, parentID) })
      
      if isExpanded {
        expandedSubrowGroups = expandedSubrowGroups.filter { !stringEquals($0, parentID) }
      } else {
        expandedSubrowGroups.append(parentID)
      }

      let subRows = subrows().filter { row in
        guard let id = subrowParentID(of: row) else { return false }
        return stringEquals(id, parentID)
      }
      
      cancelTimer(for: parentID, in: &subrowTimers)
      if isExpanded {
        // Was expanded, now collapsing → trigger slide up and fade via class
        for subRow in subRows {
          subRow.classList.add("table-row-collapsed")
        }
        let timer = window.setTimeout(250) { [self] in
          self.subrowTimers.removeAll { stringEquals($0.key, parentID) }
          guard !self.expandedSubrowGroups.contains(where: { stringEquals($0, parentID) }) else { return }
          for subRow in subRows {
            if subRow.classList.contains("table-row-collapsed") {
              subRow.classList.add("table-row-hidden")
            }
          }
          TableInstance.updateZebraStriping(for: self.table)
        }
        setTimer(timer, for: parentID, in: &subrowTimers)
      } else {
        // Expanding → show first (starting from collapsed opacity/transform), then transition in
        for subRow in subRows {
          subRow.classList.remove("table-row-hidden")
          subRow.classList.add("table-row-collapsed")
          _ = subRow.getBoundingClientRect() // Force layout reflow
        }
        TableInstance.updateZebraStriping(for: self.table)
        
        // Ensure first radio is checked on expand
        var radioToCheck: DOM.Element? = nil
        for subRow in subRows {
          if let radio = subRow.querySelector("input[type='radio']") {
            radioToCheck = radio
            break
          }
        }
        if let radio = radioToCheck as? HTML.HTMLInputElement {
          radio.checked = true
        }

        let timer = window.setTimeout(20) { [self] in
          self.subrowTimers.removeAll { stringEquals($0.key, parentID) }
          guard self.expandedSubrowGroups.contains(where: { stringEquals($0, parentID) }) else { return }
          for subRow in subRows {
            subRow.classList.remove("table-row-collapsed")
          }
        }
        setTimer(timer, for: parentID, in: &subrowTimers)
      }

      // Rotate chevron generically without CSS selector interpolation
      let historyChevronID = "lemma-history-\(parentID)-chevron"
      let subrowChevronID = "subrow-toggle-\(parentID)-chevron"
      var matchedChevron: DOM.Element? = nil
      for candidate in owned("[id], .lemma-history-toggle, .table-subrow-toggle", in: parentRow) {
        if let cid = candidate.getAttribute("id"),
          stringEquals(cid, historyChevronID) || stringEquals(cid, subrowChevronID)
        {
          matchedChevron = candidate
          break
        }
        if candidate.classList.contains("lemma-history-toggle") || candidate.classList.contains("table-subrow-toggle") {
          matchedChevron = candidate
          break
        }
      }
      if let svg = matchedChevron {
        svg.setAttribute(data("expanded"), !isExpanded)
        if svg.hasAttribute("aria-expanded") { svg.setAttribute(.ariaExpanded, !isExpanded) }
      }
    }

    private func toggleSelectAll() {
      guard let selectAll = selectAllCheckbox else { return }
      let isChecked = (selectAll as? HTML.HTMLInputElement)?.checked ?? false

      for input in rowInputs {
        (input as? HTML.HTMLInputElement)?.checked = isChecked
      }

      updateRowSelection()
    }

    private func updateRowSelection() {
      syncSelectionState(emitEvent: true)
    }

    private func syncSelectionState(emitEvent: Bool) {
      selectedRows = []

      for input in rowInputs {
        if (input as? HTML.HTMLInputElement)?.checked == true {
          let rowID = input.getAttribute(.value)
            ?? input.closest("tr")?.getAttribute(data("row-id"))
            ?? ""
          if !stringIsEmpty(rowID) {
            selectedRows.append(rowID)
          }
        }
      }

      // Update select all checkbox state (only for multiple selection mode)
      if stringEquals(selectionMode, "multiple") {
        if let selectAll = selectAllCheckbox {
          if selectedRows.isEmpty {
            (selectAll as? HTML.HTMLInputElement)?.checked = false
            selectAll.indeterminate = false
          } else if selectedRows.count == rowInputs.count {
            (selectAll as? HTML.HTMLInputElement)?.checked = true
            selectAll.indeterminate = false
          } else {
            (selectAll as? HTML.HTMLInputElement)?.checked = false
            selectAll.indeterminate = true
          }
        }
      }

      if emitEvent {
        // Dispatch selection change event
        let joinedRows = stringJoin(selectedRows, separator: ",")
        let event = CustomEvent(type: "table-selection-change", detail: joinedRows)
        self.table.dispatchEvent(event)
      }
    }

    /// A row's sort key in a column: the `data-sort-value` on the cell itself
    /// or its content (a date's signed year or an unformatted count), else the
    /// cell's text.
    private static func sortKey(_ row: DOM.Element, column: Int) -> (text: String, valued: Bool) {
      let cells = Array(row.querySelectorAll(":scope > td, :scope > th"))
      guard column < cells.count else { return ("", false) }
      if let value = cells[column].getAttribute(data("sort-value")) {
        return (value, true)
      }
      if let valued = cells[column].querySelector("[data-sort-value]"),
        let value = valued.getAttribute(data("sort-value"))
      {
        return (value, true)
      }
      return (cells[column].textContent, false)
    }

    /// Whether `a` goes before `b`: machine numeric keys (`compareNumericSortKeys`)
    /// or formatted integers as numbers, else text. Missing cells (`""`, `"—"`)
    /// always sort last regardless of direction.
    private static func precedes(_ a: DOM.Element, _ b: DOM.Element, column: Int, ascending: Bool) -> Bool {
      let keyA = sortKey(a, column: column)
      let keyB = sortKey(b, column: column)
      return TableView.precedesSortKey(keyA, keyB, ascending: ascending)
    }

    private func toggleSort(columnID: String) {
      let descending = currentSort.map {
        stringEquals($0.columnID, columnID) && stringEquals($0.direction, "asc")
      } ?? false
      applySort(columnID: columnID, direction: descending ? "desc" : "asc", initial: false)
    }

    private func applySort(columnID: String, direction: String, initial: Bool) {
      let isAscending = stringEquals(direction, "asc")
      currentSort = (columnID, direction)

      // Find column index by locating the th with the matching sort button
      let headerCells = columnHeaders
      var columnIndex = -1
      for i in 0..<headerCells.count {
        var matched = false
        for sortEl in headerCells[i].querySelectorAll("[data-column-id]") {
          if let cid = sortEl.getAttribute("data-column-id"), stringEquals(cid, columnID) {
            matched = true
            break
          }
        }
        if matched {
          columnIndex = i
          break
        }
      }
      guard columnIndex >= 0 else { return }

      // Get tbody and its rows.
      guard let tbodyEl = tableTable.querySelector(":scope > tbody") else { return }
      // Ensure localized `<time datetime="...">` cells carry fresh machine sort keys
      // (`YYYYMMDD` for dates, local seconds `0...86399` for times, epoch ms for instants)
      // even if `loader.js` ran earlier or rows arrived dynamically.
      LocalTimeHydration.refreshSortValues(in: tbodyEl, column: columnIndex)
      let sortableRows = tbodyEl.querySelectorAll(":scope > tr")
      guard sortableRows.count > 1 else { return }

      // Build row groups hierarchically:
      // - A top-level batch group (headerRow, directSubRows, lemmaGroups: [(parentRow, historyRows)])
      var batchGroups: [(
        headerRow: DOM.Element, directSubRows: [DOM.Element],
        lemmaGroups: [(parentRow: DOM.Element, historyRows: [DOM.Element])]
      )] = []
      
      for row in sortableRows {
        let classList = row.getAttribute(.class) ?? ""
        let isBatchHeader = stringContains(classList, "table-group-header")
        let isSubRow = stringContains(classList, "lemma-history-sub-row") || stringContains(classList, "table-sub-row")
        let isGroupChild = stringContains(classList, "batch-group-child") || stringContains(classList, "table-group-child")
        
        if isBatchHeader {
          batchGroups.append((headerRow: row, directSubRows: [], lemmaGroups: []))
        } else if isSubRow {
          if !batchGroups.isEmpty {
            let lastBatchIdx = batchGroups.count - 1
            if !batchGroups[lastBatchIdx].lemmaGroups.isEmpty {
              let lastLemmaIdx = batchGroups[lastBatchIdx].lemmaGroups.count - 1
              batchGroups[lastBatchIdx].lemmaGroups[lastLemmaIdx].historyRows.append(row)
            } else {
              batchGroups[lastBatchIdx].directSubRows.append(row)
            }
          }
        } else if isGroupChild {
          if !batchGroups.isEmpty {
            batchGroups[batchGroups.count - 1].lemmaGroups.append((parentRow: row, historyRows: []))
          }
        } else {
          // Flat row
          batchGroups.append((headerRow: row, directSubRows: [], lemmaGroups: []))
        }
      }

      // Sort top-level groups (batch headers or flat rows)
      batchGroups.sort { a, b in
        Self.precedes(a.headerRow, b.headerRow, column: columnIndex, ascending: isAscending)
      }

      // Sort lemma groups locally inside each batch group
      for i in 0..<batchGroups.count {
        batchGroups[i].lemmaGroups.sort { a, b in
          Self.precedes(a.parentRow, b.parentRow, column: columnIndex, ascending: isAscending)
        }
      }

      // Reorder DOM hierarchically
      for bg in batchGroups {
        tbodyEl.appendChild(bg.headerRow)
        for sr in bg.directSubRows {
          tbodyEl.appendChild(sr)
        }
        for lg in bg.lemmaGroups {
          tbodyEl.appendChild(lg.parentRow)
          for hr in lg.historyRows {
            tbodyEl.appendChild(hr)
          }
        }
      }

      // Animate sort indicator chevrons and sync aria-sort on column headers
      for btn in sortButtons {
        guard let btnColumnID = btn.getAttribute(data("column-id")) else { continue }
        let isActive = stringEquals(btnColumnID, columnID)
        btn.closest("th")?.setAttribute("aria-sort", isActive ? (isAscending ? "ascending" : "descending") : "none")

        let icon = btn.querySelector(".table-sort-icon")
        guard let icon = icon else { continue }

        if isActive {
          // Show and animate the chevron morph for the active sort column
          icon.setAttribute(data("active"), true)
          if let chevron = AnimatedUpDownChevronFactory.from(element: icon) {
            chevron.morph(toExpanded: isAscending)
          }
        } else {
          // Hide inactive columns and reset to collapsed (down-pointing)
          icon.setAttribute(data("active"), false)
          if let chevron = AnimatedUpDownChevronFactory.from(element: icon) {
            chevron.setState(expanded: false, animated: false)
          }
        }
      }

      // Restoring the rendered order must preserve the requested page and
      // must not announce a user sort or page change.
      if !initial {
        let sortData = stringJoin([columnID, direction], separator: ":")
        self.table.dispatchEvent(CustomEvent(type: "table-sort-change", detail: sortData))
      }
      if hasOwnedClientPager {
        if !initial { goToPage(1) }
      } else {
        TableInstance.updateZebraStriping(for: self.table)
      }
    }

    private func paginationMetrics() -> (
      isPaginated: Bool,
      pageSize: Int,
      allDataRows: [DOM.Element],
      topLevelRows: [DOM.Element],
      displayTotal: Int,
      maxPage: Int
    ) {
      let isPaginated = stringEquals(table.getAttribute(data("paginate")) ?? "false", "true")
      let isServerPaginated = stringEquals(table.getAttribute(data("paginate-server")) ?? "false", "true")
      let sizeStr = table.getAttribute(data("pagination-size")) ?? ""
      let pageSize = max(1, parseInt(sizeStr) ?? PaginationView.perPage)
      let allDataRows = owned(".table-tbody > tr").filter {
        !$0.classList.contains("table-empty-row")
          && !$0.classList.contains("table-sub-row")
          && !$0.classList.contains("lemma-history-sub-row")
      }
      let topLevelRows = allDataRows.filter {
        !$0.classList.contains("table-group-child")
          && !$0.classList.contains("batch-group-child")
      }
      let explicitTotal = parseInt(table.getAttribute(data("total-items")) ?? "")
      let displayTotal: Int
      if isServerPaginated {
        displayTotal = max(0, explicitTotal ?? topLevelRows.count)
      } else if let explicitTotal, explicitTotal >= 0 {
        displayTotal = explicitTotal
      } else {
        displayTotal = topLevelRows.count
      }
      let maxPage = displayTotal <= 0 ? 1 : (displayTotal - 1) / pageSize + 1
      return (isPaginated, pageSize, allDataRows, topLevelRows, displayTotal, maxPage)
    }

    private func syncPaginationControls(page: Int, maxPage: Int) {
      let pageStr = intToString(page)
      let maxStr = intToString(maxPage)
      let formattedMax = formatNumberWithCommas(maxPage)
      let digits = PaginationView.decimalDigits(of: maxPage)
      table.setAttribute(data("current-page"), pageStr)
      for pager in ownedClientPagers {
        pager.setAttribute(data("index"), pageStr)
        pager.setAttribute(data("count"), maxStr)
        let sizeAttr = pager.getAttribute(data("size")) ?? ""
        let pagerSize: PaginationView.Size
        if stringEquals(sizeAttr, "large") {
          pagerSize = .large
        } else if stringEquals(sizeAttr, "medium") {
          pagerSize = .medium
        } else {
          pagerSize = .normal
        }
        if let totalEl = pager.querySelector(".pagination-total") {
          if pager.querySelector(".pagination-term") != nil {
            totalEl.textContent = formattedMax
          } else {
            totalEl.textContent = stringJoin(["of ", formattedMax], separator: "")
          }
        }
        if let pageInput = pager.querySelector(".page-box") {
          PaginationView.updateBoxWidth(of: pageInput, digitCount: digits, size: pagerSize)
        }
      }
      for pageInput in paginationPageInputs {
        pageInput.setAttribute("min", "1")
        pageInput.setAttribute("max", maxStr)
        pageInput.setAttribute("value", pageStr)
        if let input = pageInput as? HTML.HTMLInputElement {
          input.value = pageStr
        }
      }
      let prevDisabled = page <= 1
      let nextDisabled = page >= maxPage
      for btn in paginationPrevBtns {
        if prevDisabled {
          btn.setAttribute(.disabled, "")
          btn.setAttribute(.ariaDisabled, true)
          btn.classList.add("pagination-disabled")
        } else {
          btn.removeAttribute(.disabled)
          btn.removeAttribute(.ariaDisabled)
          btn.classList.remove("pagination-disabled")
        }
      }
      for btn in paginationNextBtns {
        if nextDisabled {
          btn.setAttribute(.disabled, "")
          btn.setAttribute(.ariaDisabled, true)
          btn.classList.add("pagination-disabled")
        } else {
          btn.removeAttribute(.disabled)
          btn.removeAttribute(.ariaDisabled)
          btn.classList.remove("pagination-disabled")
        }
      }
    }

    /// Commits a page-box edit via the single shared `PaginationView.resolvePageInput`
    /// policy: clamps valid integers into `1...maxPage`, restores the committed page
    /// on malformed/fractional/empty input, syncs every pager input/metadata attribute,
    /// and skips duplicate `table-page-change` notifications.
    private func commitPageInput(_ input: HTML.HTMLInputElement) {
      guard hasOwnedClientPager else { return }
      let metrics = paginationMetrics()
      let committed = max(1, min(metrics.maxPage, currentPage))
      let resolved = PaginationView.resolvePageInput(
        input.value, currentPage: committed, totalPages: metrics.maxPage)
      if resolved == committed {
        currentPage = committed
        syncPaginationControls(page: committed, maxPage: metrics.maxPage)
        return
      }
      goToPage(resolved, emitEvent: true)
    }

    private func goToPage(_ page: Int, emitEvent: Bool = true) {
      guard hasOwnedClientPager else { return }
      let metrics = paginationMetrics()
      let targetPage = max(1, min(metrics.maxPage, page))
      let previousPage = currentPage
      currentPage = targetPage

      syncPaginationControls(page: targetPage, maxPage: metrics.maxPage)

      if metrics.isPaginated {
        let (rawStart, startOverflow) = (targetPage - 1).multipliedReportingOverflow(by: metrics.pageSize)
        let startIdx = startOverflow ? metrics.topLevelRows.count : min(rawStart, metrics.topLevelRows.count)
        let (rawEnd, endOverflow) = startIdx.addingReportingOverflow(metrics.pageSize)
        let endIdx = endOverflow ? metrics.topLevelRows.count : min(rawEnd, metrics.topLevelRows.count)

        // A page is a page of parent rows. Children come with their parent—shown
        // when the parent is on this page and its group is open, hidden
        // otherwise—rather than being counted into the page themselves.
        var visibleGroupIDs: [String] = []
        var topLevelIndex = 0
        for row in metrics.allDataRows {
          let isGroupChild =
            row.classList.contains("table-group-child")
            || row.classList.contains("batch-group-child")
          if isGroupChild { continue }
          if topLevelIndex >= startIdx && topLevelIndex < endIdx {
            row.classList.remove("table-row-hidden")
            let groupID = row.getAttribute(data("group-id")) ?? ""
            if !stringIsEmpty(groupID) { visibleGroupIDs.append(groupID) }
          } else {
            row.classList.add("table-row-hidden")
          }
          topLevelIndex += 1
        }
        for row in metrics.allDataRows {
          let isGroupChild =
            row.classList.contains("table-group-child")
            || row.classList.contains("batch-group-child")
          guard isGroupChild else { continue }
          let groupID = row.getAttribute(data("group-id")) ?? ""
          let parentOnPage = visibleGroupIDs.contains(where: { stringEquals($0, groupID) })
          let isCollapsed = collapsedGroups.contains(where: { stringEquals($0, groupID) })
          if parentOnPage && !isCollapsed {
            row.classList.remove("table-row-hidden")
          } else {
            row.classList.add("table-row-hidden")
          }
        }

        // Group children can themselves own details. Resolve their visibility
        // after both the page and the parent group's state have been applied.
        let details = subrows()
        if !details.isEmpty {
          var visibleParentIDs: [String] = []
          for row in metrics.allDataRows where !row.classList.contains("table-row-hidden") {
            if let id = subrowGroupID(of: row) { visibleParentIDs.append(id) }
          }
          for row in details {
            if TableView.isSubrowVisible(
              parentID: subrowParentID(of: row), visibleParentIDs: visibleParentIDs,
              expandedParentIDs: expandedSubrowGroups)
            {
              row.classList.remove("table-row-hidden")
            } else {
              row.classList.add("table-row-hidden")
            }
          }
        }

        // Update owned pagination info text: Showing results X–Y of Z
        let showingStart = metrics.displayTotal == 0 ? 0 : startIdx + 1
        let infoText = PaginationFooterView.showingResultsInfo(
          start: showingStart, end: endIdx, total: metrics.displayTotal)
        for infoEl in ownedClientInfoEls {
          infoEl.textContent = infoText
        }
      }

      if emitEvent && targetPage != previousPage {
        let event = CustomEvent(type: "table-page-change", detail: intToString(targetPage))
        self.table.dispatchEvent(event)
      }
      TableInstance.updateZebraStriping(for: self.table)
    }

  }

  public enum TableFactory {
    public static func createElement(
      captionContent: String,
      hideCaption: Bool = false,
      columns: [TableView.Column] = [],
      data: [TableView.Row] = [],
      useRowGroups: Bool = false,
      showVerticalBorders: Bool = false,
      selectionMode: TableView.SelectionMode? = nil,
      selectedRows: [String] = [],
      sort: TableView.Sort? = nil,
      pending: Bool = false,
      paginate: Bool = false,
      paginationPosition: TableView.PaginationPosition = .bottom,
      paginationSizeDefault: Int = PaginationView.perPage,
      customClass: String = "",
      @HTMLBuilder header: () -> [DOM.Node] = { [] },
      @HTMLBuilder thead: () -> [DOM.Node] = { [] },
      @HTMLBuilder tbody: () -> [DOM.Node] = { [] },
      @HTMLBuilder tfoot: () -> [DOM.Node] = { [] },
      @HTMLBuilder footer: () -> [DOM.Node] = { [] },
      @HTMLBuilder emptyState: () -> [DOM.Node] = { [] }
    ) -> DOM.Element {
      let view = TableView(
        captionContent: captionContent,
        hideCaption: hideCaption,
        columns: columns,
        data: data,
        useRowGroups: useRowGroups,
        showVerticalBorders: showVerticalBorders,
        selectionMode: selectionMode,
        selectedRows: selectedRows,
        sort: sort,
        pending: pending,
        paginate: paginate,
        paginationPosition: paginationPosition,
        paginationSizeDefault: paginationSizeDefault,
        class: customClass,
        header: header,
        thead: thead,
        tbody: tbody,
        tfoot: tfoot,
        footer: footer,
        emptyState: emptyState
      )
      return renderDetachedElement(view.render())
    }
  }

  public class TableHydration: @unchecked Sendable {
    public static nonisolated(unsafe) var instance: TableHydration?
    private var instances: [TableInstance] = []

    public init() {
      hydrateAllTables()
    }

    public static func hydrateIfPresent() {
      if let instance {
        instance.hydrate(in: document.body)
      } else if document.querySelector(".table-view") != nil {
        instance = TableHydration()
      }
    }

    /// Bind tables inserted by a live region without rebinding existing ones.
    public static func hydrate(in root: DOM.Element) {
      if instance == nil { instance = TableHydration() }
      instance?.hydrate(in: root)
    }

    private func hydrateAllTables() {
      hydrate(in: document.body)
    }

    static func pruneDisconnected() {
      instance?.pruneTables()
    }

    private func pruneTables() {
      instances.removeAll { table in
        guard !table.isAttached else { return false }
        table.dispose()
        return true
      }
    }

    private func hydrate(in root: DOM.Element) {
      pruneTables()
      for table in root.querySelectorAll(".table-view") {
        if stringEquals(table.getAttribute(data("table-hydrated")) ?? "", "true") {
          var matched = false
          for existing in instances where existing.matches(table) {
            existing.reconcile()
            matched = true
          }
          if matched { continue }
        }
        instances.append(TableInstance(table: table))
        table.setAttribute(data("table-hydrated"), "true")
      }
    }
  }
#endif
