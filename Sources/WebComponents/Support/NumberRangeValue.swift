import EmbeddedSwiftUtilities

/// Arbitrary-precision ASCII signed decimal comparator (`[+-]?[0-9]+(\.[0-9]+)?`)
/// shared by `NumberRangeValue` and `TableView.compareNumericSortKeys`.
/// Avoids binary64 rounding above `2^53` and wasm32 integer overflow.
public enum ExactDecimalComparator {
  public struct Parsed: Sendable {
    public let isNegative: Bool
    public let integer: [UInt8]
    public let fraction: [UInt8]
  }

  public static func parse(_ text: String) -> Parsed? {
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
    return Parsed(isNegative: isNegative, integer: integer, fraction: fraction)
  }

  /// Compares two pre-parsed strict ASCII signed decimals, returning `-1`, `0`, or `1`.
  public static func compare(_ parsedA: Parsed, _ parsedB: Parsed) -> Int {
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

  /// Compares two strict ASCII signed decimals, returning `-1`, `0`, or `1`,
  /// or `nil` when either input is not a valid signed decimal.
  public static func compare(_ a: String, _ b: String) -> Int? {
    guard let parsedA = parse(a), let parsedB = parse(b) else { return nil }
    return compare(parsedA, parsedB)
  }
}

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
  /// a valid empty range from invalid syntax or an inverted range.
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
    guard !stringContains(trimmed, "..."), let dots = stringIndexOf(trimmed, "..") else { return nil }
    return from(
      start: stringSubstring(trimmed, from: 0, to: dots),
      end: stringSubstring(trimmed, from: dots + 2))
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
    if let s = startValue, let e = endValue {
      guard let cmp = ExactDecimalComparator.compare(canonical(s), canonical(e)), cmp <= 0 else {
        return nil
      }
    }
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
    // A leading point adds a zero to the serialized endpoint.
    return digits > 0 && (bytes.count < 32 || canonical(text).utf8.count <= 32)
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
