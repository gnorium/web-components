import EmbeddedSwiftUtilities

/// A range of numbers as one URL value carries it: `1000..5000`, both ends
/// included; either end may be open (`..5000`, `1000..`). Each end is a
/// decimal as typed—`0.05`, `12`, `-3.5`—with no exponent and no grouping,
/// so a cost reads to the cent and below.
///
/// The grammar is byte work only, so the client reads one as the server
/// does (the server's `NumberRangeFilter` reads the same grammar).
public struct NumberRangeValue: Sendable, Equatable {
  /// Each end as written; nil where it is open.
  public let start: String?
  public let end: String?

  public static func == (lhs: NumberRangeValue, rhs: NumberRangeValue) -> Bool {
    stringEquals(lhs.start, rhs.start) && stringEquals(lhs.end, rhs.end)
  }

  public init(start: String?, end: String?) {
    if let start { self.start = Self.canonical(start) } else { self.start = nil }
    if let end { self.end = Self.canonical(end) } else { self.end = nil }
  }

  /// Drops a trailing decimal point (`"0."` → `"0"`, `"-12."` → `"-12"`) and
  /// supplies a leading zero before a leading point (`".5"` → `"0.5"`,
  /// `"-.5"` → `"-0.5"`) so `start..end` never produces `"..."`.
  static func canonical(_ text: String) -> String {
    var bytes = Array(text.utf8)
    if bytes.count >= 2, bytes[bytes.count - 1] == 46,
      bytes[bytes.count - 2] >= 48, bytes[bytes.count - 2] <= 57
    {
      bytes.removeLast()
    }
    if bytes.count >= 2, bytes[0] == 46, bytes[1] >= 48, bytes[1] <= 57 {
      bytes.insert(48, at: 0)
    } else if bytes.count >= 3, bytes[0] == 45, bytes[1] == 46, bytes[2] >= 48, bytes[2] <= 57 {
      bytes.insert(48, at: 1)
    }
    return String(decoding: bytes, as: UTF8.self)
  }

  /// Validation outcome for two raw endpoint strings so callers distinguish
  /// a valid empty range from invalid syntax or an inverted range (`F53`).
  public enum ValidationState: Sendable, Equatable {
    case empty
    case valid(NumberRangeValue)
    case invalidStart
    case invalidEnd
    case invalidBoth
    case inverted
  }

  /// Classifies two raw endpoint strings (`start`, `end`).
  public static func validate(start: String, end: String) -> ValidationState {
    let first = stringTrim(start)
    let last = stringTrim(end)
    let hasStart = !stringIsEmpty(first)
    let hasEnd = !stringIsEmpty(last)
    if !hasStart && !hasEnd { return .empty }
    let startBad = hasStart && !isNumber(first)
    let endBad = hasEnd && !isNumber(last)
    if startBad && endBad { return .invalidBoth }
    if startBad { return .invalidStart }
    if endBad { return .invalidEnd }
    if let range = from(start: first, end: last) {
      return .valid(range)
    }
    return .inverted
  }

  /// Reads `start..end`; nil for anything else, for an end below its start,
  /// or for a range open at both ends.
  public static func parse(_ string: String) -> NumberRangeValue? {
    let trimmed = stringTrim(string)
    guard let dots = stringIndexOf(trimmed, "..") else { return nil }
    let lower = stringTrim(stringSubstring(trimmed, from: 0, to: dots))
    let upper = stringTrim(stringSubstring(trimmed, from: dots + 2))
    var start: String?
    var end: String?
    if !stringIsEmpty(lower) {
      guard isNumber(lower) else { return nil }
      start = lower
    }
    if !stringIsEmpty(upper) {
      guard isNumber(upper) else { return nil }
      end = upper
    }
    if case .none = start, case .none = end { return nil }
    if let start, let end, let first = number(start), let last = number(end), last < first { return nil }
    return NumberRangeValue(start: start, end: end)
  }

  /// The range two typed ends make: `start..end`, an empty end left open;
  /// nil when both are empty, either end is not a decimal (`isNumber`), or
  /// the end is below the start.
  public static func from(start: String, end: String) -> NumberRangeValue? {
    let first = stringTrim(start)
    let last = stringTrim(end)
    if stringIsEmpty(first) && stringIsEmpty(last) { return nil }
    let startValue: String?
    if stringIsEmpty(first) {
      startValue = nil
    } else {
      guard isNumber(first) else { return nil }
      startValue = first
    }
    let endValue: String?
    if stringIsEmpty(last) {
      endValue = nil
    } else {
      guard isNumber(last) else { return nil }
      endValue = last
    }
    if let s = startValue, let e = endValue, let a = number(s), let b = number(e), b < a { return nil }
    return NumberRangeValue(start: startValue, end: endValue)
  }

  /// As a URL carries it.
  public var param: String { "\(start ?? "")..\(end ?? "")" }

  /// As its field reads: "1000–5000", "From 1000", "Up to 5000"—a closed en
  /// dash, as a range of days is written.
  public var label: String {
    if let start, let end { return "\(start)–\(end)" }
    if let start { return "From \(start)" }
    if let end { return "Up to \(end)" }
    return ""
  }

  /// Whether `text` is a decimal: an optional minus, digits, and at most one
  /// point among them, with a digit somewhere.
  public static func isNumber(_ text: String) -> Bool {
    let bytes = Array(text.utf8)
    guard !bytes.isEmpty, bytes.count <= 32 else { return false }
    var digits = 0
    var points = 0
    for (index, byte) in bytes.enumerated() {
      if byte >= 48 && byte <= 57 {
        digits += 1
      } else if byte == 46 {
        points += 1
        if points > 1 { return false }
      } else if byte == 45 {
        if index != 0 { return false }
      } else {
        return false
      }
    }
    return digits > 0
  }

  /// A decimal's value; nil for one that is not (`isNumber`).
  public static func number(_ text: String) -> Double? {
    guard isNumber(text) else { return nil }
    var whole = 0.0
    var fraction = 0.0
    var scale = 1.0
    var negative = false
    var afterPoint = false
    for byte in text.utf8 {
      switch byte {
      case 45: negative = true
      case 46: afterPoint = true
      default:
        let digit = Double(Int(byte - 48))
        if afterPoint {
          scale /= 10
          fraction += digit * scale
        } else {
          whole = whole * 10 + digit
        }
      }
    }
    let value = whole + fraction
    return negative ? -value : value
  }
}
