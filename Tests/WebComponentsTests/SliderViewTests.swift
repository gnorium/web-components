import XCTest
@testable import WebComponents

final class SliderViewTests: XCTestCase {
  func testSaturatingArithmeticAvoidsOverflowTraps() {
    XCTAssertEqual(SliderArithmetic.saturatingAdd(Int.max, 1), Int.max)
    XCTAssertEqual(SliderArithmetic.saturatingAdd(Int.max - 5, 10), Int.max)
    XCTAssertEqual(SliderArithmetic.saturatingAdd(Int.min, -1), Int.min)
    XCTAssertEqual(SliderArithmetic.saturatingSubtract(Int.min, 1), Int.min)
    XCTAssertEqual(SliderArithmetic.saturatingSubtract(Int.max, -1), Int.max)
    XCTAssertEqual(SliderArithmetic.saturatingMultiply(Int.max, 10), Int.max)
    XCTAssertEqual(SliderArithmetic.saturatingMultiply(Int.max / 5, 10), Int.max)
    XCTAssertEqual(SliderArithmetic.saturatingMultiply(Int.min, 10), Int.min)
    XCTAssertEqual(SliderArithmetic.saturatingMultiply(12, 10), 120)
  }

  func testWideSignedSpanFractionAndInterpolationDoNotOverflow() {
    XCTAssertEqual(SliderArithmetic.fraction(0, min: Int.min, max: Int.max), 0.5, accuracy: 1e-6)
    XCTAssertEqual(SliderArithmetic.fraction(Int.min, min: Int.min, max: Int.max), 0.0, accuracy: 1e-9)
    XCTAssertEqual(SliderArithmetic.fraction(Int.max, min: Int.min, max: Int.max), 1.0, accuracy: 1e-9)
    XCTAssertEqual(SliderView.fraction(0, min: -2_000_000_000, max: 2_000_000_000), 0.5, accuracy: 1e-9)

    XCTAssertEqual(SliderArithmetic.value(atFraction: 0.0, min: Int.min, max: Int.max), Int.min)
    XCTAssertEqual(SliderArithmetic.value(atFraction: 1.0, min: Int.min, max: Int.max), Int.max)
    XCTAssertEqual(SliderArithmetic.value(atFraction: -0.5, min: Int.min, max: Int.max), Int.min)
    XCTAssertEqual(SliderArithmetic.value(atFraction: 1.5, min: Int.min, max: Int.max), Int.max)
    XCTAssertEqual(SliderArithmetic.value(atFraction: .nan, min: Int.min, max: Int.max), Int.min)
    XCTAssertEqual(SliderArithmetic.value(atFraction: 0.5, min: -2_000_000_000, max: 2_000_000_000), 0)
  }

  func testSliderViewHandlesExtremeRangeAndStepWithoutOverflow() {
    let slider = SliderView(value: 0, min: Int.min, max: Int.max, step: Int.max)
    let html = slider.build().render()
    XCTAssertTrue(html.contains("data-page-step=\"\(Int.max)\""))
    XCTAssertTrue(html.contains("--slider-fraction: 0.5"))
  }
}
