import EmbeddedSwiftUtilities

/// Standardized machine-readable `data-sort-value` keys for `<time class="local-time-view">`
/// elements:
/// - `date`: local calendar `YYYYMMDD` (e.g. `"20260415"`)
/// - `time`: local seconds since midnight `0...86399` (e.g. `"36000"` for 10:00 AM)
/// - `date-time` / `instant`: UTC epoch milliseconds (signed `Int64` decimal string)
public enum LocalTimeSortKey {
  public static func dateSortValue(year: Int, month: Int, day: Int) -> String {
    let isNegative = year < 0
    let absYear = isNegative ? -year : year
    var yearDigits: [UInt8] = []
    var rest = absYear
    repeat {
      yearDigits.append(UInt8(48 + rest % 10))
      rest /= 10
    } while rest > 0
    while yearDigits.count < 4 { yearDigits.append(48) }
    if isNegative { yearDigits.append(45) }  // '-'
    let yearStr = String(decoding: yearDigits.reversed(), as: UTF8.self)
    return stringJoin([yearStr, TimeOfDay.twoDigits(month), TimeOfDay.twoDigits(day)], separator: "")
  }

  public static func timeSortValue(hour: Int, minute: Int, second: Int = 0) -> String {
    let total = max(0, min(86_399, hour * 3_600 + minute * 60 + second))
    return intToString(total)
  }

  public static func epochMillisSortValue(_ epochMs: Int64) -> String {
    int64ToString(epochMs)
  }

  /// Parses an ISO-8601 timestamp (`YYYY-MM-DD[T ]HH:MM[:SS[.fff...]](Z|[+-]HH:?MM)`,
  /// including signed or expanded years supported by `CalendarDate.parse`) into exact
  /// integer milliseconds since the Unix epoch without floating-point truncation or
  /// accepting trailing garbage / incomplete timezone offsets.
  public static func parseISOEpochMillis(_ iso: String) -> Int64? {
    let bytes = Array(iso.utf8)
    guard bytes.count >= 17 else { return nil }

    var sepIndex = -1
    var scan = 10
    while scan < bytes.count && scan <= 13 {
      if bytes[scan] == 84 || bytes[scan] == 32 {  // 'T' or ' '
        sepIndex = scan
        break
      }
      scan += 1
    }
    guard sepIndex >= 10, sepIndex + 6 <= bytes.count else { return nil }

    func twoDigits(at offset: Int) -> Int? {
      guard offset + 2 <= bytes.count else { return nil }
      let b0 = bytes[offset]
      let b1 = bytes[offset + 1]
      guard b0 >= 48 && b0 <= 57 && b1 >= 48 && b1 <= 57 else { return nil }
      return Int(b0 - 48) * 10 + Int(b1 - 48)
    }

    guard let day = CalendarDate.parse(stringSubstring(iso, from: 0, to: sepIndex)),
      let time = TimeOfDay.parse(stringSubstring(iso, from: sepIndex + 1, to: sepIndex + 6))
    else { return nil }

    var pos = sepIndex + 6
    var wholeSeconds: Int64 = 0
    var millis: Int64 = 0

    if pos < bytes.count, bytes[pos] == 58 {  // ':'
      pos += 1
      guard let sec = twoDigits(at: pos), sec >= 0, sec <= 60 else { return nil }
      wholeSeconds = Int64(sec)
      pos += 2
      if pos < bytes.count, bytes[pos] == 46 {  // '.'
        pos += 1
        let fracStart = pos
        var fracDigits = 0
        var fracMillis: Int64 = 0
        while pos < bytes.count, bytes[pos] >= 48, bytes[pos] <= 57 {
          let digit = Int64(bytes[pos] - 48)
          if fracDigits == 0 {
            fracMillis += digit * 100
          } else if fracDigits == 1 {
            fracMillis += digit * 10
          } else if fracDigits == 2 {
            fracMillis += digit
          }
          fracDigits += 1
          pos += 1
        }
        guard pos > fracStart else { return nil }
        millis = fracMillis
      }
    }

    guard pos < bytes.count else { return nil }
    let tz = bytes[pos]
    var offsetMinutes: Int64 = 0
    if tz == 90 || tz == 122 {  // 'Z' / 'z'
      pos += 1
    } else if tz == 43 || tz == 45 {  // '+' / '-'
      let sign: Int64 = tz == 43 ? 1 : -1
      pos += 1
      guard let offH = twoDigits(at: pos), offH >= 0, offH <= 23 else { return nil }
      pos += 2
      if pos < bytes.count, bytes[pos] == 58 {  // ':'
        pos += 1
      }
      guard let offM = twoDigits(at: pos), offM >= 0, offM <= 59 else { return nil }
      pos += 2
      offsetMinutes = sign * Int64(offH * 60 + offM)
    } else {
      return nil
    }
    guard pos == bytes.count else { return nil }

    let utcMinutes = Int64(day.dayNumber) * 1_440 + Int64(time.minutes) - offsetMinutes
    let (utcSeconds, mulSecOverflow) = utcMinutes.multipliedReportingOverflow(by: 60)
    guard !mulSecOverflow else { return nil }
    let (totalSeconds, addSecOverflow) = utcSeconds.addingReportingOverflow(wholeSeconds)
    guard !addSecOverflow else { return nil }
    let (secMillis, mulMsOverflow) = totalSeconds.multipliedReportingOverflow(by: 1_000)
    guard !mulMsOverflow else { return nil }
    let (epochMs, addMsOverflow) = secMillis.addingReportingOverflow(millis)
    guard !addMsOverflow else { return nil }
    return epochMs
  }
}

#if SERVER
  import CSSBuilder
  import DesignTokens
  import DOMBuilder
  import Foundation
  import HTMLBuilder
  import WebTypes

  /// Renders a `<time>` element with an ISO 8601 `datetime` attribute and a UTC fallback display.
  /// WASM hydration converts the display to the user's local timezone.
  public struct LocalTimeView: HTMLContent {
    /// The sizes a stamp comes in.
    ///
    /// A closed set, deliberately. The size used to be any `CSS.Length` the
    /// caller liked, and the rule was written with that value inside its own
    /// selector—so each distinct value needed a rule of its own, and only the
    /// ones the stylesheet catalog happened to build ever got one. Every
    /// other stamp rendered with no size rule at all.
    ///
    /// Variants can be cataloged because there are finitely many of them.
    /// Arbitrary values cannot. That is the whole difference, and it is why a
    /// component's styling varies over named variants and never over values.
    public enum Size: String, Sendable, CaseIterable {
      case medium16 = "medium-16"

      var length: CSS.Length {
        switch self {
        case .medium16: return fontSizeMedium16
        }
      }
    }

    /// The colors a stamp comes in, for the same reason.
    public enum Tone: String, Sendable, CaseIterable {
      case base
      case subtle

      var color: CSS.Color {
        switch self {
        case .base: return colorBase
        case .subtle: return colorSubtle
        }
      }
    }

    /// What of the moment a stamp shows: the day and time ("Jun 15, 2026
    /// at 9:10 AM"), the day alone ("Jun 15, 2026"), as a table's "on"
    /// column, the time alone ("9:10 AM"), as its "at" column, or the exact
    /// instant—to the second ("Oct 16, 2026 at 12:52:22 PM"), where the
    /// second matters (a payment's time). Once hydrated, no stamp names a
    /// zone: it is the reader's own local time. Only the server's text,
    /// before hydration, carries the "UTC" suffix, because it is not local.
    public enum Format: String, Sendable {
      case dateTime = "date-time"
      case instant
      case date
      case time
    }

    let date: Date
    let size: Size
    let tone: Tone
    let format: Format
    let fallbackSuffix: String

    public init(
      date: Date,
      size: Size = .medium16,
      tone: Tone = .base,
      format: Format = .dateTime,
      fallbackSuffix: String = "UTC"
    ) {
      self.date = date
      self.size = size
      self.tone = tone
      self.format = format
      self.fallbackSuffix = fallbackSuffix
    }

    public func build() -> DOM.Node {
      return time { Self.text(date, format: format, fallbackSuffix: fallbackSuffix) }
        .datetime(Self.iso(date))
        .data("format", format.rawValue)
        .data("sort-value", Self.sortValue(date, format: format))
        .class("local-time-view local-time-\(size.rawValue) local-time-\(tone.rawValue)")
        .style {
          // Every variant, every time. The set is small and closed, so the
          // sheet holds all of it and one file serves every stamp on the site.
          for variant in Size.allCases {
            selector("&.local-time-\(variant.rawValue)") {
              fontSize(variant.length)
            }
          }
          for variant in Tone.allCases {
            selector("&.local-time-\(variant.rawValue)") {
              color(variant.color)
            }
          }
        }
    }

    /// Canonical integer epoch milliseconds for `date`, shared by `iso(_:)`,
    /// `sortValue(_:format:)`, and `text(_:format:fallbackSuffix:)`.
    static func epochMillis(_ date: Date) -> Int64 {
      let rawMillis = (date.timeIntervalSince1970 * 1_000.0).rounded(.down)
      guard rawMillis.isFinite, rawMillis >= Double(Int64.min), rawMillis < Double(Int64.max) else {
        return 0
      }
      return Int64(rawMillis)
    }

    /// The stamp's words, drawn by integer arithmetic on the calendar—never
    /// a `DateFormatter`. On Linux a formatter given the reader's zone hands
    /// it to CoreFoundation, which loads the zone's file from the image's
    /// tzdata and traps when that file is missing: a browser's
    /// "Asia/Calcutta" is a zone ICU knows (so the request binds it) but one
    /// Ubuntu's tzdata no longer ships (it moved to tzdata-legacy), and the
    /// first table to draw a day or a time crashed the server (2026-10-16).
    /// The offset comes from `ViewerZone`, the same as every other local day.
    ///
    /// "Jun 15, 2026 at 9:10 AM UTC" (the day and time, UTC until the client
    /// hydrates), "Jun 15, 2026 at 9:10:05 AM UTC" (the instant), "Jun 15,
    /// 2026" (the day) or "9:10 AM" (the time), the last two in the reader's
    /// zone.
    static func text(_ date: Date, format: Format, fallbackSuffix: String) -> String {
      let epochMs = epochMillis(date)
      let seconds = epochMs / 1_000 - (epochMs % 1_000 < 0 ? 1 : 0)
      let utcMinutes = seconds / 60 - (seconds % 60 < 0 ? 1 : 0)
      switch format {
      case .date:
        return ViewerZone.localDay(epochMinutes: utcMinutes).display
      case .time:
        return TimeOfDay(minutes: ViewerZone.wallMinutes(epochMinutes: utcMinutes, zone: ViewerZone.identifier)).text12
      case .dateTime, .instant:
        let day = CalendarDate(dayNumber: Int(utcMinutes / 1_440 - (utcMinutes % 1_440 < 0 ? 1 : 0)))
        let clock = TimeOfDay(minutes: Int(utcMinutes % 1_440))
        let second = Int(((seconds % 60) + 60) % 60)
        let time = format == .instant
          ? "\(clock.hour12):\(TimeOfDay.twoDigits(clock.minute)):\(TimeOfDay.twoDigits(second)) \(clock.isPM ? "PM" : "AM")"
          : clock.text12
        return "\(day.display) at \(time) \(fallbackSuffix)"
      }
    }

    /// Machine-readable `data-sort-value` matching `LocalTimeSortKey`:
    /// `YYYYMMDD` for `.date`, seconds since midnight `0...86399` for `.time`,
    /// and UTC epoch milliseconds for `.dateTime` / `.instant`.
    public static func sortValue(_ date: Date, format: Format) -> String {
      let epochMs = epochMillis(date)
      let seconds = epochMs / 1_000 - (epochMs % 1_000 < 0 ? 1 : 0)
      let utcMinutes = seconds / 60 - (seconds % 60 < 0 ? 1 : 0)
      let second = Int(((seconds % 60) + 60) % 60)
      switch format {
      case .date:
        let day = ViewerZone.localDay(epochMinutes: utcMinutes)
        return LocalTimeSortKey.dateSortValue(year: day.year, month: day.month, day: day.day)
      case .time:
        let wallMinutes = ViewerZone.wallMinutes(epochMinutes: utcMinutes, zone: ViewerZone.identifier)
        return LocalTimeSortKey.timeSortValue(hour: wallMinutes / 60, minute: wallMinutes % 60, second: second)
      case .dateTime, .instant:
        return LocalTimeSortKey.epochMillisSortValue(epochMs)
      }
    }

    /// The `datetime` attribute: ISO 8601 in UTC from integer epoch milliseconds,
    /// serializing nonzero milliseconds (e.g. `"2026-06-15T09:10:05.250Z"`) so
    /// hydration preserves sub-second sort precision.
    static func iso(_ date: Date) -> String {
      let epochMs = epochMillis(date)
      let seconds = epochMs / 1_000 - (epochMs % 1_000 < 0 ? 1 : 0)
      let millis = Int(epochMs - seconds * 1_000)
      let days = seconds / 86_400 - (seconds % 86_400 < 0 ? 1 : 0)
      let ofDay = Int(seconds - days * 86_400)
      let day = CalendarDate(dayNumber: Int(days))
      let base =
        "\(day.iso)T\(TimeOfDay.twoDigits(ofDay / 3_600)):\(TimeOfDay.twoDigits(ofDay / 60 % 60)):\(TimeOfDay.twoDigits(ofDay % 60))"
      if millis == 0 {
        return "\(base)Z"
      }
      let frac = String(
        decoding: [
          UInt8(48 + millis / 100),
          UInt8(48 + (millis / 10) % 10),
          UInt8(48 + millis % 10),
        ],
        as: UTF8.self
      )
      return "\(base).\(frac)Z"
    }
  }
#endif

#if CLIENT
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import WebAPIs
  import WebTypes

  /// Hydrates all `<time class="local-time-view">` elements on the page,
  /// converting their UTC fallback text to the user's local timezone—and,
  /// the same way, any element carrying `data-local-time-iso`, whose stamp is
  /// one part of a sentence rather than the whole of it.
  public class LocalTimeHydration: @unchecked Sendable {
    public static nonisolated(unsafe) var instance: LocalTimeHydration?

    public init() {
      hydrate()
    }

    public static func hydrateIfPresent() {
      guard
        document.querySelector(".local-time-view") != nil
          || document.querySelector("[data-local-time-iso]") != nil
      else { return }
      instance = LocalTimeHydration()
    }

    public func hydrate() {
      let elements = document.querySelectorAll("time.local-time-view")
      for element in elements {
        Self.refreshSortValue(on: element)
        if stringEquals(element.getAttribute(data("localised")) ?? "", "true") { continue }
        guard let iso = element.getAttribute("datetime") else { continue }
        let format = element.getAttribute(data("format")) ?? ""
        // The exact instant: to the second, with the reader's zone.
        if stringEquals(format, "instant") {
          guard let text = formatLocalInstant(iso) else { continue }
          element.textContent = text
          element.setAttribute("title", text)
          element.closest("td")?.setAttribute("title", text)
          element.setAttribute(data("localised"), "true")
          continue
        }
        // A table's "on" or "at" cell: the day or the time alone, in the
        // reader's clock.
        if !stringIsEmpty(format), !stringEquals(format, "date-time") {
          guard let epochMs = LocalTimeSortKey.parseISOEpochMillis(iso) else { continue }
          let moment = JSDate(time: Double(epochMs))
          let text = stringEquals(format, "date")
            ? CalendarDate(year: moment.fullYear, month: moment.month + 1, day: moment.date).display
            : TimeOfDay(hour: moment.hours, minute: moment.minutes).text12
          element.textContent = text
          element.closest("td")?.setAttribute("title", text)
          element.setAttribute(data("localised"), "true")
          continue
        }
        guard let localString = formatLocalDate(iso) else { continue }
        element.textContent = localString
        element.setAttribute("title", localString)
        element.closest("td")?.setAttribute("title", localString)
        element.setAttribute(data("localised"), "true")
      }
      // A stamp inside a sentence: the two halves around it are given as
      // attributes, so the sentence is rebuilt rather than parsed. When the
      // carrier is a tooltip trigger the sentence lives in its bubble, which
      // is where the reader will see it.
      //
      // Idempotent (user, 2026-10-12): a later pass (a live region, a
      // fragment) leaves a carrier it already wrote—marked with the moment it
      // wrote—and never writes into a tooltip's trigger, whose bubble has by
      // then moved to the page's portal: the trigger's own content (its ⓘ)
      // stays.
      for element in document.querySelectorAll("[data-local-time-iso]") {
        guard let iso = element.getAttribute("data-local-time-iso") else { continue }
        let format = element.getAttribute("data-local-time-format") ?? ""
        let prefix = element.getAttribute("data-local-time-prefix") ?? ""
        let suffix = element.getAttribute("data-local-time-suffix") ?? ""
        let signature = stringJoin([iso, format, prefix, suffix], separator: "|")
        if stringEquals(element.dataset["localTimeWritten"] ?? "", signature) { continue }
        let bubble = TooltipHydration.bubble(of: element)
        if stringContains(element.className, "tooltip-trigger"), bubble == nil { continue }
        let localString: String?
        if stringEquals(format, "dot") {
          localString = LocalTimeSortKey.parseISOEpochMillis(iso).map { Self.formatDotDateTime(epochMs: Double($0)) }
        } else {
          localString = formatLocalDate(iso)
        }
        guard let localString else { continue }
        let target = bubble ?? element
        target.textContent = stringJoin([prefix, localString, suffix], separator: "")
        element.dataset["localTimeWritten"] = signature
      }
    }

    /// Formats epoch milliseconds as `"MMM d, yyyy · h:mm a"` in the browser's
    /// local timezone (for trace round dividers, both SSR-hydrated and live).
    public static func formatDotDateTime(epochMs: Double) -> String {
      let moment = JSDate(time: epochMs)
      let day = CalendarDate(year: moment.fullYear, month: moment.month + 1, day: moment.date).display
      let clock = TimeOfDay(hour: moment.hours, minute: moment.minutes).text12
      return stringJoin([day, " · ", clock], separator: "")
    }

    /// Computes the standardized `data-sort-value` for an ISO-8601 timestamp and
    /// `LocalTimeView.Format` string in the browser's local timezone.
    public static func sortValue(iso: String, format: String) -> String? {
      guard let epochMs = LocalTimeSortKey.parseISOEpochMillis(iso) else { return nil }
      if stringEquals(format, "date") {
        let moment = JSDate(time: Double(epochMs))
        return LocalTimeSortKey.dateSortValue(
          year: moment.fullYear, month: moment.month + 1, day: moment.date)
      }
      if stringEquals(format, "time") {
        let moment = JSDate(time: Double(epochMs))
        let seconds = epochMs / 1_000 - (epochMs % 1_000 < 0 ? 1 : 0)
        let second = Int(((seconds % 60) + 60) % 60)
        return LocalTimeSortKey.timeSortValue(
          hour: moment.hours, minute: moment.minutes, second: second)
      }
      return LocalTimeSortKey.epochMillisSortValue(epochMs)
    }

    /// Writes `data-sort-value` on a `<time datetime="...">` element from its
    /// ISO attribute and `data-format` (`"date-time"` when omitted).
    public static func refreshSortValue(on element: DOM.Element) {
      guard let iso = element.getAttribute("datetime") else { return }
      let formatAttr = element.getAttribute(data("format")) ?? ""
      let format = stringIsEmpty(formatAttr) ? "date-time" : formatAttr
      guard let key = sortValue(iso: iso, format: format) else { return }
      element.setAttribute(data("sort-value"), key)
    }

    /// Refreshes `data-sort-value` on `<time datetime="...">` cells in `column`
    /// inside `tbody` immediately prior to client-side sorting.
    public static func refreshSortValues(in tbody: DOM.Element, column: Int) {
      for row in tbody.querySelectorAll("tr") {
        let cells = Array(row.querySelectorAll(":scope > td, :scope > th"))
        guard column >= 0 && column < cells.count else { continue }
        for stamp in cells[column].querySelectorAll("time[datetime]") {
          refreshSortValue(on: stamp)
        }
      }
    }
  }
#endif
