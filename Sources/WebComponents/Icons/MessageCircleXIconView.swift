import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `message-circle-x` (ISC; THIRD_PARTY_NOTICES.md): Dismiss a
/// pending `@gnorium` call locution. Round speech bubble marks locutions
/// (distinct from square speech bubbles for revision drumrolls); carried flat
/// into the 1024 tight box with butt caps and miter joins. SERVER + CLIENT.
public struct MessageCircleXIconView: HTMLContent {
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
      path().d(M(676, 348), L(348, 676))
      path().d(M(348, 348), L(676, 676))
    }
    .class(stringIsEmpty(`class`) ? "message-circle-x-icon-view" : "message-circle-x-icon-view \(`class`)")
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

  public enum MessageCircleXIconFactory {
    public static func createElement(
      size: CSS.Length,
      class: String = ""
    ) -> DOM.Element {
      let view = MessageCircleXIconView(size: size, class: `class`)
      return renderDetachedElement(view.render(), in: .span)
    }
  }
#endif
