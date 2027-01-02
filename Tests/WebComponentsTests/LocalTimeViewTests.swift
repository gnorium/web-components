import Foundation
import XCTest
@testable import WebComponents

/// The stamp draws its words without a `DateFormatter` (Linux traps on a
/// zone missing from the image's tzdata, "Asia/Calcutta"); these hold the
/// words to what the formatter wrote, where the formatter still works.
final class LocalTimeViewTests: XCTestCase {
  private func formatted(_ date: Date, _ pattern: String, zone: String) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = TimeZone(identifier: zone)
    formatter.dateFormat = pattern
    return formatter.string(from: date)
  }

  func testWordsMatchTheFormatterInEveryZone() {
    let instants: [TimeInterval] = [
      0, 1_781_515_805, 1_792_152_328.75, 1_792_108_799, 1_792_108_800, 1_773_552_600, 1_793_510_999,
      951_782_400, 1_234_567_890, 4_102_444_799,
    ]
    for zone in ["UTC", "Asia/Kolkata", "Asia/Calcutta", "America/New_York", "Australia/Lord_Howe", "Pacific/Chatham"] {
      ViewerZone.$named.withValue(zone) {
        for interval in instants {
          let date = Date(timeIntervalSince1970: interval)
          XCTAssertEqual(LocalTimeView.text(date, format: .date, fallbackSuffix: "UTC"), formatted(date, "MMM d, yyyy", zone: zone), "\(interval) \(zone)")
          XCTAssertEqual(LocalTimeView.text(date, format: .time, fallbackSuffix: "UTC"), formatted(date, "h:mm a", zone: zone), "\(interval) \(zone)")
          XCTAssertEqual(
            LocalTimeView.text(date, format: .dateTime, fallbackSuffix: "UTC"),
            formatted(date, "MMM d, yyyy 'at' h:mm a", zone: "UTC") + " UTC", "\(interval)")
          XCTAssertEqual(
            LocalTimeView.text(date, format: .instant, fallbackSuffix: "UTC"),
            formatted(date, "MMM d, yyyy 'at' h:mm:ss a", zone: "UTC") + " UTC", "\(interval)")
          let isoFormatter = ISO8601DateFormatter()
          if LocalTimeView.epochMillis(date) % 1_000 != 0 {
            isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
          }
          XCTAssertEqual(LocalTimeView.iso(date), isoFormatter.string(from: date), "\(interval)")
        }
      }
    }
  }

  func testRendersTheReaderZone() {
    let date = Date(timeIntervalSince1970: 1_792_152_328)  // 2026-10-16T12:05:28Z
    ViewerZone.$named.withValue("Asia/Calcutta") {
      let html = LocalTimeView(date: date, format: .time).build().render()
      XCTAssertTrue(html.contains(">5:35 PM<"), html)
      XCTAssertTrue(html.contains("datetime=\"2026-10-16T12:05:28Z\""), html)
    }
  }

  func testMillisecondPrecisionSurvivesISOSerializationAndSortKeyParsing() throws {
    let first = Date(timeIntervalSince1970: 1.25)
    let second = Date(timeIntervalSince1970: 1.75)
    let oneMs = Date(timeIntervalSince1970: 1.001)
    let preEpoch = Date(timeIntervalSince1970: -0.25)
    let whole = Date(timeIntervalSince1970: 1.0)

    XCTAssertEqual(LocalTimeView.iso(first), "1970-01-01T00:00:01.250Z")
    XCTAssertEqual(LocalTimeView.iso(second), "1970-01-01T00:00:01.750Z")
    XCTAssertEqual(LocalTimeView.iso(oneMs), "1970-01-01T00:00:01.001Z")
    XCTAssertEqual(LocalTimeView.iso(preEpoch), "1969-12-31T23:59:59.750Z")
    XCTAssertEqual(LocalTimeView.iso(whole), "1970-01-01T00:00:01Z")

    XCTAssertEqual(LocalTimeView.sortValue(first, format: .instant), "1250")
    XCTAssertEqual(LocalTimeView.sortValue(second, format: .instant), "1750")
    XCTAssertEqual(LocalTimeView.sortValue(oneMs, format: .instant), "1001")
    XCTAssertEqual(LocalTimeView.sortValue(preEpoch, format: .instant), "-250")

    XCTAssertEqual(LocalTimeSortKey.parseISOEpochMillis(LocalTimeView.iso(first)), 1250)
    XCTAssertEqual(LocalTimeSortKey.parseISOEpochMillis(LocalTimeView.iso(second)), 1750)
    XCTAssertEqual(LocalTimeSortKey.parseISOEpochMillis("1970-01-01T00:00:01.001Z"), 1001)
    XCTAssertEqual(LocalTimeSortKey.parseISOEpochMillis("1970-01-01T00:00:01.1Z"), 1100)
    XCTAssertEqual(LocalTimeSortKey.parseISOEpochMillis("1970-01-01T00:00:01.25Z"), 1250)
    XCTAssertEqual(LocalTimeSortKey.parseISOEpochMillis("1970-01-01T00:00:01.1239Z"), 1123)
    XCTAssertEqual(LocalTimeSortKey.parseISOEpochMillis(LocalTimeView.iso(preEpoch)), -250)
  }

  func testParseISOEpochMillisRejectsTrailingGarbageAndIncompleteOffsets() {
    for invalid in [
      "2026-01-01T12:00:00Zjunk",
      "2026-01-01T12:00:00+01:",
      "2026-01-01T12:00:00+01",
      "2026-01-01T12:00:00+01:5",
      "2026-01-01T12:00:00+01:00extra",
      "2026-01-01T12:00:00.Z",
      "2026-01-01T12:00:00",
      "2026-01-01T12:00:1Z",
      "2026-01-01T12:00:00+24:00",
      "2026-01-01T12:00:00+01:60",
      "2026-02-30T00:00:00Z",
    ] {
      XCTAssertNil(LocalTimeSortKey.parseISOEpochMillis(invalid), invalid)
    }

    XCTAssertEqual(LocalTimeSortKey.parseISOEpochMillis("1970-01-01T00:00Z"), 0)
    XCTAssertEqual(LocalTimeSortKey.parseISOEpochMillis("1970-01-01T00:00:00z"), 0)
    XCTAssertEqual(LocalTimeSortKey.parseISOEpochMillis("1970-01-01T05:30:00+05:30"), 0)
    XCTAssertEqual(LocalTimeSortKey.parseISOEpochMillis("1970-01-01T05:30:00+0530"), 0)
    XCTAssertEqual(LocalTimeSortKey.parseISOEpochMillis("1969-12-31T20:00:00-0400"), 0)
    XCTAssertNotNil(LocalTimeSortKey.parseISOEpochMillis("-0001-12-31T23:59:59.001Z"))
    XCTAssertNotNil(LocalTimeSortKey.parseISOEpochMillis("10000-01-01T00:00:00Z"))
  }
}
