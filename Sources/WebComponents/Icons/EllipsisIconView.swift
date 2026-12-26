#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `ellipsis` (ISC; THIRD_PARTY_NOTICES.md): Lucide's `ellipsis`
  /// (ISC; THIRD_PARTY_NOTICES.md). Lucide's own geometry (lucide-static
  /// 1.60.0), carried flat into the house box: the long edge 1024, the house
  /// stroke (`iconStrokeWidth`), butt caps and miter joins, tight to the box (user,
  /// 2026-10-26).
  public struct EllipsisIconView: HTMLContent {
    let iconSize: CSS.Length
    let `class`: String

    public init(
      size: CSS.Length,
      class: String = ""
    ) {
      self.iconSize = size
      self.class = `class`
    }

    @SVGBuilder
    private static func makeShapes() -> [DOM.Node] {
      circle().cx(512).cy(104.73).r(58.18)
      circle().cx(919.27).cy(104.73).r(58.18)
      circle().cx(104.73).cy(104.73).r(58.18)
    }

    private static let spriteViewBox = "0 0 1024 210"
    private static let spriteShapes: String = {
      var out = ""
      for child in makeShapes() { child.write(to: &out, indent: 0) }
      return out
    }()
    private static let spriteID = DOM.IconSprite.symbolID(
      viewBox: spriteViewBox, shapes: spriteShapes)

    public func build() -> DOM.Node {
      let element = DOM.IconSprite.current != nil ? svg() : svg { Self.makeShapes() }
      let configured = element
        .class(stringIsEmpty(`class`) ? "ellipsis-icon-view" : "ellipsis-icon-view \(`class`)")
        .style { width(iconSize) }
        .viewBox(0, 0, 1024, 210)
        .xmlns("http://www.w3.org/2000/svg")
        .fill(.none)
        .stroke(.currentColor)
        .strokeWidth(93.09)
        .strokeLinecap(.butt)
        .strokeLinejoin(.miter)
        .ariaHidden(true)
      return configured.spriteSymbol(
        id: Self.spriteID, viewBox: Self.spriteViewBox, shapes: Self.spriteShapes)
    }
  }
#endif
