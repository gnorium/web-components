import CSSBuilder
import CSSOMBuilder
import DesignTokens
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Three equal sharp arcs around the house ring, centered at 0°, 120°, and
/// 240° (top arc crowning 12 o'clock, echo of `∴`) with 40° arcs and 80° gaps
/// (120° total ink, matching the 120° rotating sectors; butt caps). Static mark
/// for pending (and, in red, failed) global arbitration on a `Tribunal`. Its
/// turning twin is `RotatingThreeArcRingView`.
public struct ThreeArcRingView: HTMLContent {
  let iconSize: CSS.Length
  let `class`: String

  public init(
    size: CSS.Length,
    class: String = ""
  ) {
    self.iconSize = size
    self.class = `class`
  }

  /// Outer edge on the 1024 box, matching `DottedRingView` and `RingIconView`.
  static let radius: Double = 512 - iconStrokeWidth / 2

  /// Three clockwise 40° arcs separated by 80° gaps, with sharp butt caps.
  static let commands: [SVG.Path.Definition.Command] = [
    M(352.81, 74.62),
    A(radius, radius, 0, false, true, 671.19, 74.62),
    M(970.38, 592.83),
    A(radius, radius, 0, false, true, 811.19, 868.56),
    M(212.81, 868.56),
    A(radius, radius, 0, false, true, 53.62, 592.83),
  ]

  public func build() -> DOM.Node {
    svg {
      path()
        .d(Self.commands)
        .fill(.none)
        .stroke(.currentColor)
        .strokeWidth(iconStrokeWidth)
        .strokeLinecap(.butt)
    }
    .class(
      stringIsEmpty(`class`) ? "three-arc-ring-view" : "three-arc-ring-view \(`class`)"
    )
    .style { height(iconSize) }
    .viewBox(0, 0, 1024, 1024)
    .xmlns("http://www.w3.org/2000/svg")
  }
}

#if CLIENT
  import WebAPIs

  public enum ThreeArcRingFactory {
    public static func createElement(
      size: CSS.Length,
      class: String = ""
    ) -> DOM.Element {
      let view = ThreeArcRingView(size: size, class: `class`)
      return renderDetachedElement(view.render(), in: .span)
    }
  }
#endif
