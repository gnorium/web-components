import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Custom `message-circle-undo-2` composed from Lucide's `message-circle-x`
/// bubble and `undo-2` U-turn arrow (ISC; THIRD_PARTY_NOTICES.md): Reopen a
/// dismissed `@gnorium` call locution. Round speech bubble marks locutions
/// (distinct from square speech bubbles for revision drumrolls); carried flat
/// into the 1024 tight box with butt caps and miter joins. SERVER + CLIENT.
public struct MessageCircleUndo2IconView: HTMLContent {
  let iconSize: CSS.Length
  let `class`: String

  public init(
    size: CSS.Length,
    class: String = ""
  ) {
    self.iconSize = size
    self.class = `class`
  }

  public func build() -> DOM.Node {
    svg {
      path().d(
        M(92.72, 714.08), A(93.09, 93.09, 0, false, true, 97.08, 768.4), L(47.51, 921.53),
        A(46.55, 46.55, 0, false, false, 105.04, 975.88), L(263.9, 929.45),
        A(93.09, 93.09, 0, false, true, 315.05, 933.73), A(465.4, 465.4, 0, true, false, 92.72, 714.08))
      path().d(M(444, 557), L(316, 429), L(444, 301))
      path().d(
        M(316, 429), L(588, 429), A(140, 140, 0, false, true, 728, 569),
        A(140, 140, 0, false, true, 588, 709), L(464, 709))
    }
    .class(
      stringIsEmpty(`class`)
        ? "message-circle-undo-2-icon-view"
        : "message-circle-undo-2-icon-view \(`class`)"
    )
    .style { height(iconSize) }
    .viewBox(0, 0, 1024, 1024)
    .xmlns("http://www.w3.org/2000/svg")
    .fill(.none)
    .stroke(.currentColor)
    .strokeWidth(93.09)
    .strokeLinecap(.butt)
    .strokeLinejoin(.miter)
    .ariaHidden(true)
    .build()
  }
}

#if CLIENT
  import WebAPIs

  public enum MessageCircleUndo2IconFactory {
    public static func createElement(
      size: CSS.Length,
      class: String = ""
    ) -> DOM.Element {
      let view = MessageCircleUndo2IconView(size: size, class: `class`)
      return renderDetachedElement(view.render(), in: .span)
    }
  }
#endif
