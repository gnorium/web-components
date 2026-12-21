import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide Lab's `floppy-disk-2` (ISC; THIRD_PARTY_NOTICES.md): Save: keep what
/// was entered; an action button's verb mark. Carried flat into the house box
/// (1024 long edge, `93.09` stroke, round caps and joins, tight to the box).
/// SERVER + CLIENT: client code renders it too.
public struct FloppyDisk2IconView: HTMLContent {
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
        M(149.98, 977.45), A(103.43, 103.43, 0, 0, 1, 46.55, 874.02), L(46.55, 149.98),
        A(103.43, 103.43, 0, 0, 1, 149.98, 46.55), L(718.87, 46.55), L(977.45, 305.13),
        L(977.45, 874.02), A(103.43, 103.43, 0, 0, 1, 874.02, 977.45), Z())
      rect().x(253.41).y(46.55).width(362.02).height(258.59)
      circle().cx(512).cy(615.43).r(103.43)
    }
    .class(stringIsEmpty(`class`) ? "floppy-disk-2-icon-view" : "floppy-disk-2-icon-view \(`class`)")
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

#if CLIENT
  import WebAPIs

  public enum FloppyDisk2IconFactory {
    public static func createElement(
      size: CSS.Length,
      class: String = ""
    ) -> DOM.Element {
      let view = FloppyDisk2IconView(size: size, class: `class`)
      return renderDetachedElement(view.render(), in: .span)
    }
  }
#endif
