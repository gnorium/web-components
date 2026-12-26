#if SERVER
  import CSSBuilder
  import DesignTokens
  import DOMBuilder
  import HTMLBuilder
  import MathMLBuilder
  import WebTypes
  import XMLUtilities

  /// A transcript's formula drawn as the browser draws MathML (MathML Core):
  /// the page's reading (``TEIView``, each symbol a word) and a diff's
  /// (``DiffView``, the formula whole) draw it alike.
  ///
  /// A mark that could not be read (TEI's `<gap>` in MathML's `<semantics>`,
  /// gnorium-python `bibliographic_explication/formulas.py`) draws nothing, as
  /// a gap in the text draws nothing: its reason is a statement about the
  /// page, kept in the markup, never a symbol on it (user, 2026-10-30).
  public struct TEIMathView: HTMLContent {
    /// How a token element is drawn: attributes of its own, and its content.
    public struct Token {
      public let attributes: [(String, String)]
      public let content: [DOM.Node]

      public init(attributes: [(String, String)] = [], content: [DOM.Node]) {
        self.attributes = attributes
        self.content = content
      }
    }

    let formula: TEIMath
    let tokens: @Sendable ([TEILine.Run]) -> Token

    /// `tokens` draws a token's runs; by default, their text. An operator's
    /// text should stay the `<mo>`'s own text: MathML Core finds its spacing
    /// (a fence's none, a relation's thick space) by that text, and an
    /// element around it loses it ("sin ( x )").
    public init(_ formula: TEIMath, tokens: @escaping @Sendable ([TEILine.Run]) -> Token = TEIMathView.text) {
      self.formula = formula
      self.tokens = tokens
    }

    public static func text(_ runs: [TEILine.Run]) -> Token {
      Token(content: [DOM.Text(runs.map(\.text).joined())])
    }

    private static let supportedEncloseNotations: Set<String> = [
      "updiagonalstrike", "downdiagonalstrike", "horizontalstrike", "verticalstrike",
      "box", "roundedbox", "circle",
      "top", "bottom", "left", "right",
      "actuarial", "madruwb", "longdiv",
    ]

    public func build() -> DOM.Node {
      func drawn(_ node: TEIMath.Node) -> DOM.Node {
        switch node {
        case .element(let name, let attributes, let children):
          return MathML.MathMLElement(name, attributes: attributes.map { ($0.name, $0.value) }) {
            for child in children { drawn(child) }
          }
        case .token(let name, let attributes, let runs):
          let token = tokens(runs)
          return MathML.MathMLElement(name, attributes: attributes.map { ($0.name, $0.value) } + token.attributes) {
            token.content
          }
        case .gap(let reason):
          // Drawn as nothing: its reason is a statement about the page.
          return MathML.MathMLElement("mtext", attributes: [("class", "tei-math-gap"), ("data-reason", reason)]) {}
        case .enclose(let notations, let attributes, let children):
          var renderedAttrs = attributes.map { ($0.name, $0.value) }
          renderedAttrs.append(("class", "tei-math-enclose"))
          renderedAttrs.append(("data-notation", notations.joined(separator: " ")))
          if notations.contains(where: { !Self.supportedEncloseNotations.contains($0) }) {
            renderedAttrs.append(("data-notation-unsupported", "true"))
          }
          return MathML.MathMLElement("mrow", attributes: renderedAttrs) {
            for child in children { drawn(child) }
          }
        }
      }
      return span {
        MathML.MathMLElement("math", attributes: [("display", formula.display ? "block" : "inline")]) {
          for node in formula.content { drawn(node) }
        }
      }
      .class("tei-math-view")
      .data("display", formula.display ? "block" : "inline")
      .style {
        // A formula set on its own line scrolls within the page's width
        // rather than widening it.
        selector("&[data-display='block']") {
          display(.block)
          maxWidth(perc(100))
          overflowX(.auto)
          overflowY(.hidden)
        }
        selector("& .tei-math-enclose") {
          position(.relative)
        }
        selector("& .tei-math-enclose[data-notation~='updiagonalstrike']") {
          backgroundImage(
            "linear-gradient(to top right, transparent calc(50% - 0.75px), currentColor 50%, transparent calc(50% + 0.75px))")
        }
        selector("& .tei-math-enclose[data-notation~='downdiagonalstrike']") {
          backgroundImage(
            "linear-gradient(to bottom right, transparent calc(50% - 0.75px), currentColor 50%, transparent calc(50% + 0.75px))")
        }
        selector("& .tei-math-enclose[data-notation~='updiagonalstrike'][data-notation~='downdiagonalstrike']") {
          backgroundImage(
            "linear-gradient(to top right, transparent calc(50% - 0.75px), currentColor 50%, transparent calc(50% + 0.75px)), linear-gradient(to bottom right, transparent calc(50% - 0.75px), currentColor 50%, transparent calc(50% + 0.75px))")
        }
        selector("& .tei-math-enclose[data-notation~='horizontalstrike']") {
          backgroundImage(
            "linear-gradient(to bottom, transparent calc(50% - 0.75px), currentColor 50%, transparent calc(50% + 0.75px))")
        }
        selector("& .tei-math-enclose[data-notation~='verticalstrike']") {
          backgroundImage(
            "linear-gradient(to right, transparent calc(50% - 0.75px), currentColor 50%, transparent calc(50% + 0.75px))")
        }
        selector("& .tei-math-enclose[data-notation~='box']") {
          border(borderWidthBase, .solid, .currentColor)
          padding(0, spacing2)
        }
        selector("& .tei-math-enclose[data-notation~='roundedbox']") {
          border(borderWidthBase, .solid, .currentColor)
          borderRadius(borderRadiusBase)
          padding(0, spacing2)
        }
        selector("& .tei-math-enclose[data-notation~='circle']") {
          border(borderWidthBase, .solid, .currentColor)
          borderRadius(borderRadiusCircle)
          padding(0, spacing4)
        }
        selector("& .tei-math-enclose[data-notation~='top']") {
          borderTop(borderWidthBase, .solid, .currentColor)
        }
        selector("& .tei-math-enclose[data-notation~='bottom']") {
          borderBottom(borderWidthBase, .solid, .currentColor)
        }
        selector("& .tei-math-enclose[data-notation~='left']") {
          borderLeft(borderWidthBase, .solid, .currentColor)
          paddingInlineStart(spacing2)
        }
        selector("& .tei-math-enclose[data-notation~='right']") {
          borderRight(borderWidthBase, .solid, .currentColor)
          paddingInlineEnd(spacing2)
        }
        selector("& .tei-math-enclose[data-notation~='actuarial']") {
          borderTop(borderWidthBase, .solid, .currentColor)
          borderRight(borderWidthBase, .solid, .currentColor)
          paddingInlineEnd(spacing2)
        }
        selector("& .tei-math-enclose[data-notation~='madruwb']") {
          borderBottom(borderWidthBase, .solid, .currentColor)
          borderRight(borderWidthBase, .solid, .currentColor)
          paddingInlineEnd(spacing2)
        }
        selector("& .tei-math-enclose[data-notation~='longdiv']") {
          borderTop(borderWidthBase, .solid, .currentColor)
          borderLeft(borderWidthBase, .solid, .currentColor)
          borderTopLeftRadius(borderRadiusBase)
          paddingInlineStart(spacing4)
        }
        selector("& .tei-math-enclose[data-notation-unsupported='true']") {
          outline(borderWidthBase, .dashed, .currentColor)
          padding(0, spacing2)
        }
      }
      .build()
    }
  }
#endif
