import XCTest
@testable import WebComponents

final class DateRangeValueTests: XCTestCase {
  func testOnlyTwoDotsSeparateRelativeOrFixedBounds() {
    for value in ["0...5", "-7d...-1d", "-7d...", "...2026-01-01T00:00Z", "2026-01-01T00:00Z..."] {
      XCTAssertNil(DateRangeValue.parse(value), value)
    }
    XCTAssertEqual(DateRangeValue.parse("-7d..-1d")?.param, "-7d..-1d")
    XCTAssertEqual(DateRangeValue.parse("..2026-01-01T00:00Z")?.param, "..2026-01-01T00:00Z")
  }

  func testAcceptedBoundaryInstantsUse64BitMinutes() throws {
    let latest = try XCTUnwrap(DateRangeValue.parse("9999-01-01T00:00Z.."))
    guard case .instant(let minutes)? = latest.start else { return XCTFail("Missing instant") }
    XCTAssertEqual(minutes, 4_222_846_080)
    XCTAssertGreaterThan(minutes, Int64(Int32.max))
    XCTAssertEqual(latest.param, "9999-01-01T00:00Z..")
    for instant in ["0000-01-01T00:00Z", "0001-01-01T00:00Z", "1969-12-31T23:59Z", "9999-12-31T23:59Z"] {
      let value = try XCTUnwrap(DateRangeValue.parse("\(instant).."))
      XCTAssertEqual(value.param, "\(instant)..")
    }
  }

  func testSignedAndExpandedYearsPreserveSignAndRoundTripFixedRanges() throws {
    let yearZeroJan1 = try XCTUnwrap(CalendarDate.parse("0000-01-01"))
    let previousDay = yearZeroJan1.adding(days: -1)
    XCTAssertEqual(previousDay.year, -1)
    XCTAssertEqual(previousDay.iso, "-0001-12-31")
    let parsedNegative = try XCTUnwrap(CalendarDate.parse("-0001-12-31"))
    XCTAssertEqual(parsedNegative.year, -1)
    XCTAssertEqual(parsedNegative.month, 12)
    XCTAssertEqual(parsedNegative.day, 31)
    XCTAssertEqual(parsedNegative.iso, "-0001-12-31")

    for invalid in ["-0000-01-01", "02026-01-01", "-02026-01-01", "+2026-01-01", "100-01-01"] {
      XCTAssertNil(CalendarDate.parse(invalid), invalid)
    }

    try ViewerZone.$named.withValue("UTC") {
      let dec31 = CalendarDate(year: 9999, month: 12, day: 31)
      let fixed = DateRangeValue.fixed(dec31, dec31)
      XCTAssertEqual(fixed.param, "9999-12-31T00:00Z..10000-01-01T00:00Z")
      let parsed = try XCTUnwrap(DateRangeValue.parse(fixed.param))
      XCTAssertEqual(parsed.param, fixed.param)
      XCTAssertEqual(parsed.days().start?.iso, "9999-12-31")
      XCTAssertEqual(parsed.days().end?.iso, "9999-12-31")
    }

    try ViewerZone.$named.withValue("Asia/Kolkata") {
      let fixed = DateRangeValue.fixed(yearZeroJan1, yearZeroJan1)
      XCTAssertTrue(fixed.param.hasPrefix("-0001-12-31T"), fixed.param)
      let parsed = try XCTUnwrap(DateRangeValue.parse(fixed.param))
      XCTAssertEqual(parsed.days().start?.iso, "0000-01-01")
      XCTAssertEqual(parsed.days().end?.iso, "0000-01-01")
    }
  }

  func testEveryPresetRespectsBothInclusiveDateLimits() throws {
    let now = try XCTUnwrap(DateRangeValue.parseInstant("2026-10-09T12:00Z"))
    try ViewerZone.$named.withValue("UTC") {
      for preset in DateRangeValue.presets {
        let value = try XCTUnwrap(DateRangeValue.parse(preset.value))
        let days = value.days(now: now)
        let first = try XCTUnwrap(days.start)
        let last = try XCTUnwrap(days.end)
        XCTAssertTrue(value.isWithin(min: first, max: last, now: now), preset.label)
        XCTAssertFalse(value.isWithin(min: first.adding(days: 1), max: nil, now: now), preset.label)
        XCTAssertFalse(value.isWithin(min: nil, max: last.adding(days: -1), now: now), preset.label)
        XCTAssertEqual(last.iso, "2026-10-09")
      }
      let week = try XCTUnwrap(DateRangeValue.parse("-7d.."))
      XCTAssertFalse(week.isWithin(min: CalendarDate.parse("2026-10-05"), max: nil, now: now))
      let today = try XCTUnwrap(DateRangeValue.parse("-1d.."))
      XCTAssertFalse(today.isWithin(min: nil, max: CalendarDate.parse("2026-10-08"), now: now))
    }
  }

  func testHourlyBoundsResolveFromOneInstantAcrossMidnight() throws {
    let now = try XCTUnwrap(DateRangeValue.parseInstant("2026-10-09T00:30Z"))
    try ViewerZone.$named.withValue("UTC") {
      let hour = try XCTUnwrap(DateRangeValue.parse("-1h.."))
      XCTAssertEqual(hour.days(now: now).start?.iso, "2026-10-08")
      XCTAssertEqual(hour.days(now: now).end?.iso, "2026-10-09")
      let interval = try XCTUnwrap(DateRangeValue.parse("-48h..-24h"))
      XCTAssertEqual(interval.days(now: now).start?.iso, "2026-10-07")
      XCTAssertEqual(interval.days(now: now).end?.iso, "2026-10-08")
      // The upper endpoint excludes the minute at exactly midnight.
      let midnight = try XCTUnwrap(DateRangeValue.parseInstant("2026-10-09T00:00Z"))
      XCTAssertEqual(interval.days(now: midnight).end?.iso, "2026-10-07")
    }
  }

  func testHourlyBoundsUseTheViewersCalendarDay() throws {
    let now = try XCTUnwrap(DateRangeValue.parseInstant("2026-10-08T19:00Z"))
    try ViewerZone.$named.withValue("Asia/Kolkata") {
      let hour = try XCTUnwrap(DateRangeValue.parse("-1h.."))
      XCTAssertEqual(hour.days(now: now).start?.iso, "2026-10-08")
      XCTAssertEqual(hour.days(now: now).end?.iso, "2026-10-09")
      let interval = try XCTUnwrap(DateRangeValue.parse("-48h..-24h"))
      XCTAssertEqual(interval.days(now: now).start?.iso, "2026-10-07")
      XCTAssertEqual(interval.days(now: now).end?.iso, "2026-10-08")
    }
    try ViewerZone.$named.withValue("America/New_York") {
      let interval = try XCTUnwrap(DateRangeValue.parse("-48h..-24h"))
      XCTAssertEqual(interval.days(now: now).start?.iso, "2026-10-06")
      XCTAssertEqual(interval.days(now: now).end?.iso, "2026-10-07")
    }
  }

  func testInvertedRelativeRangesAreRejected() {
    for invalid in [
      "2026-10-08T00:00Z..2026-10-01T00:00Z",
      "2026-10-01T00:00Z..2026-10-01T00:00Z",
      "-1h..-7h",
      "-7h..-7h",
      "-24h..-48h",
      "-1d..-7d",
      "-1d..-2d",
    ] {
      XCTAssertNil(DateRangeValue.parse(invalid), invalid)
    }
    for valid in [
      "-1d..-1d",
      "-7d..-1d",
      "-48h..-24h",
      "..-2d",
      "..-1h",
      "-7d..",
      "-2d..-12h",
      "-1d..-24h",
      "-2d..-48h",
      "-24h..-3d",
      "-1d..-48h",
      "-1h..-3d",
      "-1h..-7d",
      "-48h..-1d",
      "-48h..-3d",
    ] {
      XCTAssertNotNil(DateRangeValue.parse(valid), valid)
    }
  }
}
