import HTMLBuilder
import MarkdownUtilities
import XCTest
@testable import WebComponents

/// Wave 43 (`WP-43D`, Finding `F16`):
/// Verifies `MarkdownView` defaults to `MarkdownRenderer.ImagePolicy.sameOriginOnly`
/// so discussions, prompts, and session views never auto-load third-party images,
/// while preserving same-origin images, framed code blocks, and explicit opt-in to
/// `.allowRemoteNoReferrer`.
final class Wave43MarkdownViewImagePolicyTests: XCTestCase {

  func testMarkdownViewDefaultsToSameOriginOnlyAndBlocksRemoteImageBeacons() {
    let standalone = MarkdownView("![track](https://evil.example/pixel.gif)").render()
    XCTAssertFalse(standalone.contains("<img"), standalone)
    XCTAssertTrue(standalone.contains("href=\"https://evil.example/pixel.gif\""), standalone)
    XCTAssertTrue(standalone.contains("rel=\"noopener noreferrer\""), standalone)
    XCTAssertTrue(standalone.contains("referrerpolicy=\"no-referrer\""), standalone)
    XCTAssertTrue(standalone.contains("class=\"markdown-external-image\""), standalone)
    XCTAssertTrue(standalone.contains(">track</a>"), standalone)

    let emptyAlt = MarkdownView("![](https://evil.example/pixel.gif)").render()
    XCTAssertFalse(emptyAlt.contains("<img"), emptyAlt)
    XCTAssertTrue(emptyAlt.contains("href=\"https://evil.example/pixel.gif\""), emptyAlt)
    XCTAssertTrue(emptyAlt.contains(">External image</a>"), emptyAlt)

    let inline = MarkdownView("Before ![beacon](http://evil.example/b.png) after").render()
    XCTAssertFalse(inline.contains("<img"), inline)
    XCTAssertTrue(
      inline.contains(
        "<a href=\"http://evil.example/b.png\" rel=\"noopener noreferrer\" referrerpolicy=\"no-referrer\" class=\"markdown-external-image\">beacon</a>"),
      inline)
  }

  func testMarkdownViewDefaultPolicyPreservesSameOriginImagesAndFramedCodeBlocks() {
    let html = MarkdownView("![Diagram](/images/local.png)\n\n```swift\nlet answer = 42\n```").render()
    XCTAssertTrue(html.contains("<img src=\"/images/local.png\" alt=\"Diagram\" />"), html)
    XCTAssertFalse(html.contains("markdown-external-image"), html)
    XCTAssertTrue(html.contains("code-block-view"), html)
  }

  func testMarkdownViewExplicitAllowRemoteNoReferrerPermitsRemoteImageWithNoReferrer() {
    let html = MarkdownView(
      "![Photo](https://cdn.example/photo.png)",
      imagePolicy: .allowRemoteNoReferrer
    ).render()
    XCTAssertTrue(
      html.contains("<img src=\"https://cdn.example/photo.png\" alt=\"Photo\" referrerpolicy=\"no-referrer\" />"),
      html)
    XCTAssertFalse(html.contains("markdown-external-image"), html)
  }
}
