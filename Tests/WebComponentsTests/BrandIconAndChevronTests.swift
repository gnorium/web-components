import DOMBuilder
import DesignTokens
import Foundation
import HTMLBuilder
import WebTypes
import XCTest
@testable import WebComponents

final class BrandIconAndChevronTests: XCTestCase {
  private func attribute(_ name: String, in element: DOM.Element) -> String? {
    element.attributes.first { $0.0 == name }?.1
  }

  private func descendants(of element: DOM.Element) -> [DOM.Element] {
    var found: [DOM.Element] = []
    for child in element.children {
      if let childElement = child as? DOM.Element {
        found.append(childElement)
        found.append(contentsOf: descendants(of: childElement))
      }
    }
    return found
  }

  func testInstagramLogoIconUsesFullPercentageStopsAndUniqueGradientIdsPerInstance() throws {
    let firstNode = try XCTUnwrap(InstagramLogoIconView(size: px(24)).build() as? DOM.Element)
    let secondNode = try XCTUnwrap(InstagramLogoIconView(size: px(24)).build() as? DOM.Element)

    let firstHTML = firstNode.render()
    let secondHTML = secondNode.render()

    for expectedStop in [
      "offset=\"0%\"",
      "offset=\"12.42%\"",
      "offset=\"56.72%\"",
      "offset=\"69.42%\"",
      "offset=\"100%\"",
    ] {
      XCTAssertTrue(firstHTML.contains(expectedStop), "Missing expected gradient stop \(expectedStop)")
    }
    for buggyStop in [
      "offset=\"0.1242%\"",
      "offset=\"0.5672%\"",
      "offset=\"0.6942%\"",
      "offset=\"1%\"",
    ] {
      XCTAssertFalse(firstHTML.contains(buggyStop), "Found fractional gradient stop \(buggyStop)")
    }

    let firstIds = Set(
      descendants(of: firstNode)
        .compactMap { attribute("id", in: $0) }
        .filter { $0.hasPrefix("ig-grad-") }
    )
    let secondIds = Set(
      descendants(of: secondNode)
        .compactMap { attribute("id", in: $0) }
        .filter { $0.hasPrefix("ig-grad-") }
    )

    XCTAssertEqual(firstIds.count, 4)
    XCTAssertEqual(secondIds.count, 4)
    XCTAssertTrue(firstIds.isDisjoint(with: secondIds), "Multiple Instagram icons emitted duplicate gradient IDs")

    for gradId in firstIds {
      XCTAssertTrue(firstHTML.contains("fill=\"url(#\(gradId))\""), "First icon missing reference to \(gradId)")
    }
    for gradId in secondIds {
      XCTAssertTrue(secondHTML.contains("fill=\"url(#\(gradId))\""), "Second icon missing reference to \(gradId)")
    }
  }

  func testFacebookLogoIconUsesUniqueClipPathIdsPerInstance() throws {
    let firstNode = try XCTUnwrap(FacebookLogoIconView(size: px(24)).build() as? DOM.Element)
    let secondNode = try XCTUnwrap(FacebookLogoIconView(size: px(24)).build() as? DOM.Element)

    let firstIds = Set(
      descendants(of: firstNode)
        .compactMap { attribute("id", in: $0) }
        .filter { $0.hasPrefix("facebook-clip-") }
    )
    let secondIds = Set(
      descendants(of: secondNode)
        .compactMap { attribute("id", in: $0) }
        .filter { $0.hasPrefix("facebook-clip-") }
    )

    XCTAssertEqual(firstIds.count, 1)
    XCTAssertEqual(secondIds.count, 1)
    XCTAssertTrue(firstIds.isDisjoint(with: secondIds), "Multiple Facebook icons emitted duplicate clipPath IDs")

    let firstId = try XCTUnwrap(firstIds.first)
    let secondId = try XCTUnwrap(secondIds.first)
    XCTAssertTrue(firstNode.render().contains("clip-path=\"url(#\(firstId))\""))
    XCTAssertTrue(secondNode.render().contains("clip-path=\"url(#\(secondId))\""))
  }

  func testThreadsLogoIconUsesThemeFollowingExtremeFills() throws {
    let themedHTML = ThreadsLogoIconView(size: px(24)).build().render()
    XCTAssertTrue(themedHTML.contains("fill=\"var(--extreme)\""))
    XCTAssertTrue(themedHTML.contains("fill=\"var(--extreme-inverted)\""))
    XCTAssertFalse(themedHTML.contains("fill=\"black\""))
    XCTAssertFalse(themedHTML.contains("fill=\"white\""))

    let monoHTML = ThreadsLogoIconView(size: px(24), fill: colorBlue, monochrome: true).build().render()
    XCTAssertTrue(monoHTML.contains("fill=\"var(--color-blue)\""))
    XCTAssertTrue(monoHTML.contains("fill=\"var(--color-inverted)\""))
  }

  func testAnimatedUpDownChevronIsAriaHidden() throws {
    for (id, expanded) in [("", false), ("", true), ("sort-col", false), ("sort-col", true)] {
      let svgElement = try XCTUnwrap(
        AnimatedUpDownChevronView(id: id, expanded: expanded, size: px(16)).build() as? DOM.Element
      )
      XCTAssertEqual(attribute("aria-hidden", in: svgElement), "true")
    }
  }

  func testAnimatedChevronsMatchStandardTightIconStrokeWidthAndRTLRotation() throws {
    var upDownNode: DOM.Node?
    var rightDownNode: DOM.Node?
    let css = HTMLGlobalStyle.collecting {
      upDownNode = AnimatedUpDownChevronView(id: "ud", expanded: false, size: px(16)).build()
      rightDownNode = AnimatedRightDownChevronView(id: "rd", expanded: false, size: px(16)).build()
    }.currentStyleSheets().map(\.css).joined(separator: "\n")

    let upDownHTML = try XCTUnwrap(upDownNode).render()
    let rightDownHTML = try XCTUnwrap(rightDownNode).render()
    XCTAssertTrue(upDownHTML.contains("stroke-width=\"93.09\""), upDownHTML)
    XCTAssertTrue(rightDownHTML.contains("stroke-width=\"93.09\""), rightDownHTML)
    XCTAssertTrue(upDownHTML.contains("viewBox=\"0 0 1024 577.82\""), upDownHTML)
    XCTAssertTrue(css.contains(":dir(rtl)") && css.contains("rotate(90deg)"), css)
  }
}
