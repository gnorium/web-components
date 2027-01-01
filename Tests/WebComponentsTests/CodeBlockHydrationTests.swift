import DOMBuilder
import HTMLBuilder
import WebTypes
import XCTest
@testable import WebComponents

/// Verifies that `CodeBlockView.shouldFramePre` protects Raw transcripts,
/// locution Markdown source, tool-call/tools JSON, compaction stubs, prompt
/// source blocks, and `[data-code-block-skip]` markers from generic `<pre>`
/// wrapping while still allowing plain Markdown fences, and that failed
/// `IntersectionObserver` handles (`< 0`) immediately highlight rather than
/// being retained in `observers`.
final class CodeBlockHydrationTests: XCTestCase {
  private func render(_ build: () -> DOM.Node) throws -> DOM.Element {
    var node: DOM.Node?
    _ = HTMLGlobalStyle.collecting { node = build() }
    return try XCTUnwrap(node as? DOM.Element)
  }

  private func attribute(_ name: String, in element: DOM.Element) -> String? {
    element.attributes.first { $0.0 == name }?.1
  }

  private func descendants(of element: DOM.Element) -> [DOM.Element] {
    var out: [DOM.Element] = [element]
    for child in element.children {
      if let childElement = child as? DOM.Element {
        out.append(contentsOf: descendants(of: childElement))
      }
    }
    return out
  }

  // MARK: - Structured <pre> Framing Guard

  func testShouldFramePreAllowsPlainAndLanguageFencedPre() {
    XCTAssertTrue(
      CodeBlockView.shouldFramePre(
        className: "",
        hasCodeSyntaxAttr: false,
        hasRawSourceAttr: false,
        hasRawLiveAttr: false,
        hasCallSourceAttr: false,
        hasSkipAttr: false))
    XCTAssertTrue(
      CodeBlockView.shouldFramePre(
        className: "language-swift",
        hasCodeSyntaxAttr: false,
        hasRawSourceAttr: false,
        hasRawLiveAttr: false,
        hasCallSourceAttr: false,
        hasSkipAttr: false))
    XCTAssertTrue(CodeBlockView.shouldFramePre(className: "language-xml"))
  }

  func testShouldFramePreRejectsStructuredAndRawPreClasses() {
    let protectedClasses = [
      "mermaid",
      "code-view",
      "chat-template-raw-view",
      "chat-template-raw-view computorium-session-output-raw",
      "computorium-session-output-raw",
      "computorium-session-output-thinking-source",
      "locution-body-raw",
      "computorium-session-tool-call-json",
      "computorium-session-tools-json",
      "computorium-session-compaction-stub-json",
      "computorium-session-compaction-prompt",
      "computorium-session-prompt-body",
      "computorium-session-template-text computorium-session-template-before",
      "computorium-session-input-statement",
      "prompt-text-source",
      "prompt-preview-file-content",
      "tool-field-block",
    ]
    for className in protectedClasses {
      XCTAssertFalse(
        CodeBlockView.shouldFramePre(
          className: className,
          hasCodeSyntaxAttr: false,
          hasRawSourceAttr: false,
          hasRawLiveAttr: false,
          hasCallSourceAttr: false,
          hasSkipAttr: false),
        "Expected structured <pre> class '\(className)' never to be wrapped in .code-block-view")
    }
  }

  func testShouldFramePreRejectsCodeSyntaxRawCallSourceAndSkipAttributes() {
    XCTAssertFalse(
      CodeBlockView.shouldFramePre(
        className: "",
        hasCodeSyntaxAttr: true,
        hasRawSourceAttr: false,
        hasRawLiveAttr: false,
        hasCallSourceAttr: false,
        hasSkipAttr: false))
    XCTAssertFalse(
      CodeBlockView.shouldFramePre(
        className: "language-swift",
        hasCodeSyntaxAttr: false,
        hasRawSourceAttr: true,
        hasRawLiveAttr: false,
        hasCallSourceAttr: false,
        hasSkipAttr: false))
    XCTAssertFalse(
      CodeBlockView.shouldFramePre(
        className: "language-swift",
        hasCodeSyntaxAttr: false,
        hasRawSourceAttr: false,
        hasRawLiveAttr: true,
        hasCallSourceAttr: false,
        hasSkipAttr: false))
    XCTAssertFalse(
      CodeBlockView.shouldFramePre(
        className: "",
        hasCodeSyntaxAttr: false,
        hasRawSourceAttr: false,
        hasRawLiveAttr: false,
        hasCallSourceAttr: true,
        hasSkipAttr: false))
    XCTAssertFalse(
      CodeBlockView.shouldFramePre(
        className: "language-swift",
        hasCodeSyntaxAttr: false,
        hasRawSourceAttr: false,
        hasRawLiveAttr: false,
        hasCallSourceAttr: false,
        hasSkipAttr: true))
  }

  // MARK: - Failed IntersectionObserver Handle Handling

  func testObserverActionHighlightsImmediatelyWhenRegistrationFails() {
    XCTAssertEqual(CodeBlockView.observerAction(for: -1), .highlightImmediately)
    XCTAssertEqual(CodeBlockView.observerAction(for: Int32.min), .highlightImmediately)
    XCTAssertEqual(CodeBlockView.observerAction(for: 0), .observe)
    XCTAssertEqual(CodeBlockView.observerAction(for: 7), .observe)
  }

  // MARK: - SSR Contract Parity

  func testCodeBlockViewSSRRendersFramedHeaderCopyButtonAndPreCode() throws {
    let root = try render {
      CodeBlockView(language: "swift", codeHTML: "let answer = 42").build()
    }
    XCTAssertEqual(attribute("class", in: root), "code-block-view")
    let nodes = descendants(of: root)
    XCTAssertNotNil(nodes.first { attribute("class", in: $0) == "code-block-header" })
    XCTAssertNotNil(nodes.first { attribute("class", in: $0) == "code-block-copy" })
    let pre = try XCTUnwrap(nodes.first { $0.tag == "pre" })
    let code = try XCTUnwrap(pre.children.compactMap { $0 as? DOM.Element }.first { $0.tag == "code" })
    XCTAssertEqual(attribute("class", in: code), "language-swift")
  }

  func testCodeViewAndCodeEditorEnforceLTRIsolationAndFlagNonASCIILines() throws {
    var viewNode: DOM.Node?
    var editorNode: DOM.Node?
    let css = HTMLGlobalStyle.collecting {
      viewNode = CodeView("<p>مرحبا</p>", language: "xml").build()
      editorNode = CodeEditorView(id: "ed", name: "xml", value: "<p>漢字</p>", ariaLabel: "TEI XML").build()
    }.currentStyleSheets().map(\.css).joined(separator: "\n")

    let viewEl = try XCTUnwrap(viewNode as? DOM.Element)
    let editorEl = try XCTUnwrap(editorNode as? DOM.Element)
    XCTAssertEqual(attribute("dir", in: viewEl), "ltr")
    XCTAssertEqual(attribute("dir", in: editorEl), "ltr")
    XCTAssertTrue(css.contains("unicode-bidi: isolate") || css.contains("unicode-bidi:isolate"), css)
    XCTAssertTrue(css.contains("direction: ltr") || css.contains("direction:ltr"), css)

    let flags = CodeLines.nonASCIILines(in: Array("ascii\nمرحبا\nplain\n漢字\n".utf8))
    XCTAssertEqual(flags, [false, true, false, true, false])
  }
}
