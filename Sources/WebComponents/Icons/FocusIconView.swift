import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `focus` (ISC; THIRD_PARTY_NOTICES.md): the non-human Vigil role
/// mark. Lucide's own geometry, carried flat into the house box: 1024×1024,
/// house stroke (`iconStrokeWidth`, 93.09), round caps and joins, tight to the
/// box. SERVER + CLIENT: InfoChipView renders it.
public struct FocusIconView: HTMLContent {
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
      circle().cx(512).cy(512).r(155.15)
      path().d(
        M(253.42, 46.55), L(149.98, 46.55), A(103.43, 103.43, 0, 0, 0, 46.55, 149.98), L(46.55, 253.42))
      path().d(
        M(977.45, 253.42), L(977.45, 149.98), A(103.43, 103.43, 0, 0, 0, 874.02, 46.55),
        L(770.58, 46.55))
      path().d(
        M(46.55, 770.58), L(46.55, 874.02), A(103.43, 103.43, 0, 0, 0, 149.98, 977.45),
        L(253.42, 977.45))
      path().d(
        M(770.58, 977.45), L(874.02, 977.45), A(103.43, 103.43, 0, 0, 0, 977.45, 874.02),
        L(977.45, 770.58))
    }
    .class(stringIsEmpty(`class`) ? "focus-icon-view" : "focus-icon-view \(`class`)")
    .style { height(iconSize) }
    .viewBox(0, 0, 1024, 1024)
    .xmlns("http://www.w3.org/2000/svg")
    .fill(.none)
    .stroke(.currentColor)
    .strokeWidth(93.09)
    .strokeLinecap(.round)
    .strokeLinejoin(.round)
    .ariaHidden(true)
    .build()
  }
}
