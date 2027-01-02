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
    let tokens: ([TEILine.Run]) -> Token

    /// `tokens` draws a token's runs; by default, their text. An operator's
    /// text should stay the `<mo>`'s own text: MathML Core finds its spacing
    /// (a fence's none, a relation's thick space) by that text, and an
    /// element around it loses it ("sin ( x )").
    public init(_ formula: TEIMath, tokens: @escaping ([TEILine.Run]) -> Token = TEIMathView.text) {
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

    private static let strikeGradients: [String: String] = [
      "updiagonalstrike":
        "linear-gradient(to top right, transparent calc(50% - 0.75px), currentColor 50%, transparent calc(50% + 0.75px))",
      "downdiagonalstrike":
        "linear-gradient(to bottom right, transparent calc(50% - 0.75px), currentColor 50%, transparent calc(50% + 0.75px))",
      "horizontalstrike":
        "linear-gradient(to bottom, transparent calc(50% - 0.75px), currentColor 50%, transparent calc(50% + 0.75px))",
      "verticalstrike":
        "linear-gradient(to right, transparent calc(50% - 0.75px), currentColor 50%, transparent calc(50% + 0.75px))",
    ]

    private static let enclosingShapeNotations: Set<String> = [
      "box", "roundedbox", "circle", "top", "bottom", "left", "right",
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
          // Accumulate all recognized strike gradients into one comma-separated
          // `background-image` list so simultaneous strikes never overwrite each
          // other, and wrap independent enclosing shapes in nested
          // `<mrow class="tei-math-enclose-layer">` elements so `circle`, `box`,
          // etc. never clobber one another's borders or radii.
          var strikeLayers: [String] = []
          var shapes: [String] = []
          var seenNotations: Set<String> = []
          for notation in notations {
            guard seenNotations.insert(notation).inserted else { continue }
            if let gradient = Self.strikeGradients[notation] {
              strikeLayers.append(gradient)
            } else if Self.enclosingShapeNotations.contains(notation) {
              shapes.append(notation)
            }
          }
          let innerNodes = children.map { drawn($0) }
          var renderedAttrs = attributes.map { ($0.name, $0.value) }
          renderedAttrs.append(("class", "tei-math-enclose"))
          renderedAttrs.append(("data-notation", notations.joined(separator: " ")))
          if notations.contains(where: { !Self.supportedEncloseNotations.contains($0) }) {
            renderedAttrs.append(("data-notation-unsupported", "true"))
          }
          if !strikeLayers.isEmpty {
            renderedAttrs.append(("style", "background-image: \(strikeLayers.joined(separator: ", "))"))
          }
          if shapes.count <= 1 {
            if let onlyShape = shapes.first {
              renderedAttrs.append(("data-enclose-shape", onlyShape))
            }
            return MathML.MathMLElement("mrow", attributes: renderedAttrs) {
              innerNodes
            }
          }
          var current: DOM.Node = MathML.MathMLElement(
            "mrow",
            attributes: [("class", "tei-math-enclose-layer"), ("data-enclose-shape", shapes[0])]
          ) {
            innerNodes
          }
          for shape in shapes.dropFirst() {
            current = MathML.MathMLElement(
              "mrow",
              attributes: [("class", "tei-math-enclose-layer"), ("data-enclose-shape", shape)]
            ) {
              [current]
            }
          }
          return MathML.MathMLElement("mrow", attributes: renderedAttrs) {
            [current]
          }
        }
      }
      var mathAttrs: [(String, String)] = [("display", formula.display ? "block" : "inline")]
      for key in formula.attributes.keys.sorted() where key != "display" {
        if let value = formula.attributes[key] {
          mathAttrs.append((key, value))
        }
      }
      return span {
        MathML.MathMLElement("math", attributes: mathAttrs) {
          for node in formula.content { drawn(node) }
        }
      }
      .class("tei-math-view")
      .data("display", formula.display ? "block" : "inline")
      .style {
        // MathML Core always lays out horizontally; isolate from vertical
        // document containers so fractions, roots, and operators keep their
        // horizontal axes.
        selector("&") {
          CSS.Property("writing-mode", "horizontal-tb")
        }
        // A formula set on its own line scrolls within the page's width
        // rather than widening it, with block padding so tall display
        // fractions and matrices never clip vertically.
        selector("&[data-display='block']") {
          display(.block)
          maxWidth(perc(100))
          overflowX(.auto)
          overflowY(.visible)
          paddingBlock(spacing4)
        }
        // Inside vertical writing-mode containers the physical X axis is the
        // block axis (columns grow horizontally), so avoid constraining
        // horizontal display formulas to a vertical column's physical width.
        selector(
          ".tei-view[data-writing-mode^='vertical'] &[data-display='block']",
          ".tei-view .tei-page-translation[data-writing-mode^='vertical'] &[data-display='block']"
        ) {
          maxWidth(.none)
          overflowX(.visible)
        }
        selector(
          ".tei-view[data-writing-mode^='vertical'] .tei-page-translation:not([data-writing-mode^='vertical']) &[data-display='block']"
        ) {
          maxWidth(perc(100))
          overflowX(.auto)
        }
        selector("& .tei-math-enclose", "& .tei-math-enclose-layer") {
          position(.relative)
        }
        selector("& [data-enclose-shape='box']") {
          border(borderWidthBase, .solid, .currentColor)
          padding(0, spacing2)
        }
        selector("& [data-enclose-shape='roundedbox']") {
          border(borderWidthBase, .solid, .currentColor)
          borderRadius(borderRadiusBase)
          padding(0, spacing2)
        }
        selector("& [data-enclose-shape='circle']") {
          border(borderWidthBase, .solid, .currentColor)
          borderRadius(borderRadiusCircle)
          padding(0, spacing4)
        }
        selector("& [data-enclose-shape='top']") {
          borderTop(borderWidthBase, .solid, .currentColor)
        }
        selector("& [data-enclose-shape='bottom']") {
          borderBottom(borderWidthBase, .solid, .currentColor)
        }
        selector("& [data-enclose-shape='left']") {
          borderLeft(borderWidthBase, .solid, .currentColor)
          paddingLeft(spacing2)
        }
        selector("& [data-enclose-shape='right']") {
          borderRight(borderWidthBase, .solid, .currentColor)
          paddingRight(spacing2)
        }
        selector("& [data-enclose-shape='actuarial']") {
          borderTop(borderWidthBase, .solid, .currentColor)
          borderRight(borderWidthBase, .solid, .currentColor)
          paddingRight(spacing2)
        }
        selector("& [data-enclose-shape='madruwb']") {
          borderBottom(borderWidthBase, .solid, .currentColor)
          borderRight(borderWidthBase, .solid, .currentColor)
          paddingRight(spacing2)
        }
        selector("& [data-enclose-shape='longdiv']") {
          borderTop(borderWidthBase, .solid, .currentColor)
          borderLeft(borderWidthBase, .solid, .currentColor)
          borderTopLeftRadius(borderRadiusBase)
          paddingLeft(spacing4)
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
