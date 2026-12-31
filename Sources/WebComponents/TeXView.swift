#if SERVER
  import CSSBuilder
  import DesignTokens
  import DOMBuilder
  import HTMLBuilder
  import TeXUtilities
  import WebTypes

  /// A TeX formula compiled directly to Presentation MathML Core.
  public struct TeXView: HTMLContent {
    let source: String
    let displayMode: Bool

    public init(_ source: String, displayMode: Bool = false) {
      self.source = source
      self.displayMode = displayMode
    }

    public func build() -> DOM.Node {
      span {
        // TeXUtilities escapes every text node and attribute before emitting MathML or fallback HTML.
        HTMLText(content: TeXRenderer.renderHTML(source, displayMode: displayMode), isRaw: true)
      }
      .class("tex-view")
      .data("display", displayMode ? "block" : "inline")
      .style {
        selector("&[data-display='block']") {
          display(.block)
          maxWidth(perc(100))
          overflowX(.auto)
          overflowY(.hidden)
        }
        selector("& math[display='block']") {
          maxWidth(perc(100))
          overflowX(.auto)
          overflowY(.hidden)
          paddingBlock(spacing4)
        }
        descendant(".tex-formula-error") {
          whiteSpace(.preWrap)
        }
        selector("& .tex-formula-error[data-tex-display='block']") {
          display(.block)
          maxWidth(perc(100))
          overflowX(.auto)
          overflowY(.hidden)
          paddingBlock(spacing4)
        }
      }
      .build()
    }
  }
#endif
