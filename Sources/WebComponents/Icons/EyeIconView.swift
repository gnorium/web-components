import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `eye` (ISC; THIRD_PARTY_NOTICES.md): the non-human Vigil role mark.
/// Lucide's own geometry, carried flat into the house box (1024 wide, round
/// caps and joins, tight to the box). SERVER + CLIENT: InfoChipView renders it.
public struct EyeIconView: HTMLContent {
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
      path().d("M49.43 388.56A46.55 46.55 0 0 1 49.43 356.16A500.36 500.36 0 0 1 974.57 356.16A46.55 46.55 0 0 1 974.57 388.56A500.36 500.36 0 0 1 49.43 388.56")
      circle().cx(512).cy(372.36).r(139.64)
    }
    .class(stringIsEmpty(`class`) ? "eye-icon-view" : "eye-icon-view \(`class`)")
    .style { width(iconSize) }
    .viewBox(0, 0, 1024, 744.73)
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
