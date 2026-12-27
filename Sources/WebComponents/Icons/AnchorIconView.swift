import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Ringed anchor icon matched to `InfoIconView` (outer ring `r=465.45` at the
/// house stroke `93.09`, inner anchor fitted to `InfoIconView`'s inner `i`
/// vertical bbox `y = 302.54..721.45` at `strokeWidth 70`): in-page anchor
/// jumps to related thread links behind the quiet footer trigger beside ⓘ.
/// Derived from Lucide's `anchor` (ISC; THIRD_PARTY_NOTICES.md), carried flat
/// into the 1024 tight box with butt caps and miter joins. SERVER + CLIENT:
/// client code renders it too.
public struct AnchorIconView: HTMLContent {
  let iconSize: CSS.Length
  let `class`: String

  public init(size: CSS.Length, class: String = "") {
    self.iconSize = size
    self.class = `class`
  }

  @SVGBuilder
  private static func makeShapes() -> [DOM.Node] {
    circle().cx(512).cy(512).r(465.45)
    circle().cx(512).cy(395.54).r(58).strokeWidth(70)
    path().d(M(512, 453.54), L(512, 686.45)).strokeWidth(70)
    path().d(M(390, 512), H(337.55), A(174.45, 174.45, 0, false, false, 686.45, 512), H(634)).strokeWidth(70)
  }

  #if SERVER
    private static let spriteViewBox = "0 0 1024 1024"
    private static let spriteShapes: String = {
      var out = ""
      for child in makeShapes() { child.write(to: &out, indent: 0) }
      return out
    }()
    private static let spriteID = DOM.IconSprite.symbolID(
      viewBox: spriteViewBox, shapes: spriteShapes)
  #endif

  public func build() -> DOM.Node {
    #if SERVER
      let element = DOM.IconSprite.current != nil ? svg() : svg { Self.makeShapes() }
    #else
      let element = svg { Self.makeShapes() }
    #endif
    let configured = element
      .class(stringIsEmpty(`class`) ? "anchor-icon-view" : stringJoin(["anchor-icon-view", `class`], separator: " "))
      .style { height(iconSize) }
      .viewBox(0, 0, 1024, 1024)
      .xmlns("http://www.w3.org/2000/svg")
      .fill(.none)
      .stroke(.currentColor)
      .strokeWidth(93.09)
      .strokeLinecap(.butt)
      .strokeLinejoin(.miter)
      .ariaHidden(true)
    #if SERVER
      return configured.spriteSymbol(
        id: Self.spriteID, viewBox: Self.spriteViewBox, shapes: Self.spriteShapes,
        shapeBuilder: { Self.makeShapes().compactMap { $0 as? DOM.Element } })
    #else
      return configured
    #endif
  }
}
